#include <assert.h>
#include <math.h>
#include <string.h>

#include "inter_processor.h"
#include "retro_classification.h"
#include "spad_format.h"
#include "system_config.h"
#include "intensity_lut.h"
#include "window_min.h"
#include "utils.h"
#include "xil_cache.h"
#include "clustering.h"

#define RAW_DISTANCE_MAX  65536

#define MAX_POWER_DELAY_BUF_COUNT 64

#define DELAY_BUF_ITEM_SIZE  ((LASER_COUNT+3)/4)

// ((21m * 0.001) - 1000) / 150 * 16;  Set to larger than 20m for margin
#define ETALON_DIST_MAX  2133 
// ceil(ETALON_DIST_MAX * CLASS_2xDIST_KP) + CLASS_2xDIST_KC)
#define ETALON_2xDIST_MAX  4500
// Assuming max of 6 columns, 3 rows, 3 spad per element and 4 pulses
// 6 * 3 * 3 * 4 = 216
#define PROBE_SIGNAL_MAX  216

#define WINDOW_MAX_SIZE    128

#define WEAK_RETRO             0x01
#define STRONG_RETRO           0x02
#define ALL_RETRO              0x03
#define ADAPTIVE_POWER         0x04
#define SMALL_RETRO            0x08
#define STRONG_OR_SMALL_RETRO  (STRONG_RETRO | SMALL_RETRO)

#define DIST_RAW2NORM(x)  B2_RAW2NROM_CONV[(int)(x)]

int post_merge_groups(const RetroCluster *ins, int count, RetroCluster *outs,
                      int limit_size, float dist_delta_max, float vsize_max);

ParametersConf parameters_conf __aligned(4);

float power_ladders[MAX_POWER_LEVEL];
float distance_ladders[RAW_DISTANCE_MAX];

u8 type_dist_to_max_powers[3][RAW_DISTANCE_MAX];

static u8 probing_max_powers[GEN2_PIXEL_PER_SCAN];
static u8 pre_max_powers[LASER_COUNT];
static u8 windowed_max_powers[LASER_COUNT];

const static float *MP_DST_LUTs[3] = { parameters_conf.type1_mp_lut , parameters_conf.type2_mp_lut,
  parameters_conf.int_cut_mp_lut };

const static float DISTANCE_BOUNDS[] = { 10.0f, 20.0f, 30.0f, 40.0f, 50.0f, 60.0f, 70.0f, 80.0f };
const static int DISTANCE_BOUNDS_SIZE = ARRAY_SIZE(DISTANCE_BOUNDS);

const static float SCALE1 = 300.0f;
const static float SCALE2 = 45000.0f;

const static float REF_SCALE1 = 40.0f;
const static float REF_SCALE2 = 1800.0f;

const static float CLASS_2xDIST_KP = 2.07165215f;
const static float CLASS_2xDIST_KC = 80.86695792f;

static float B2_RAW2NROM_CONV[RAW_DISTANCE_MAX] __aligned(4);
static float REF_RAW2YYR_CONV[RAW_DISTANCE_MAX] __aligned(4);
static float AST_RAW2YY0_CONV[RAW_DISTANCE_MAX] __aligned(4);
static float AST_RAW2YY2_CONV[RAW_DISTANCE_MAX] __aligned(4);
static float REF_RAW2SCALE2_CONV[RAW_DISTANCE_MAX] __aligned(4);
static float AST_RAW2SCALE2_CONV[RAW_DISTANCE_MAX] __aligned(4);
// static float CLASS_2xDIST_LUT[RAW_DISTANCE_MAX] __aligned(4);
static bool ETALON_LUT[ETALON_DIST_MAX][ETALON_2xDIST_MAX];
static bool RRATIO_LUT[PROBE_SIGNAL_MAX][PROBE_SIGNAL_MAX] __aligned(4);

static double SINE_LUT[GEN2_PIXEL_PER_SCAN] __aligned(4);

static u32 deq_data_buf[WINDOW_MAX_SIZE * LASER_COUNT];
static Deque deques[LASER_COUNT];
static u16 sweep_ssync_count = 0;

Tx2RxMap tx2rx_fast_map = { 0 };

float clsmerge_ddelta_max = 0.5f;
float clsmerge_vsize_max = 1500.0f;
float small_retro_dist_cutoff = 150.0f;

static inline float dist_norm(float D) {
  return MAX((D / 16.0f * 300.0f - 2000.0f) * 0.001f, 0.0f);
}

static inline float dist_norm_b2(float D) {
  return MAX((D / 16.0f * 150.0f + 1000.0f) * 0.001f, 0.0f);
}

static inline float yy0(float x) {
  return parameters_conf.yy0_k2 * x * x + parameters_conf.yy0_k1 * x + parameters_conf.yy0_c;
}

static inline float yy2(float x) {
  return parameters_conf.yy2_k2 * x * x + parameters_conf.yy2_k1 * x + parameters_conf.yy2_c;
}

static inline float yyref(float x) {
  // return parameters_conf.yy_ref_k2 * x * x + parameters_conf.yy_ref_k1 * x + parameters_conf.yy_ref_c;
  return 0.0f * x * x + parameters_conf.yy_ref_k1 * x + parameters_conf.yy_ref_c;
}

void retroClassificationTablesUpdate(void)
{
  for (int raw_d = 0; raw_d < RAW_DISTANCE_MAX; raw_d++)
  {
    float norm_d = dist_norm_b2((float)raw_d);
    B2_RAW2NROM_CONV[raw_d] = norm_d;
    REF_RAW2YYR_CONV[raw_d] = yyref(norm_d / REF_SCALE1);
    AST_RAW2YY0_CONV[raw_d] = yy0(norm_d / SCALE1);
    AST_RAW2YY2_CONV[raw_d] = yy2(norm_d / SCALE1);
    REF_RAW2SCALE2_CONV[raw_d] = norm_d / REF_SCALE2;
    AST_RAW2SCALE2_CONV[raw_d] = norm_d / SCALE2;
    // CLASS_2xDIST_LUT[raw_d] = CLASS_2xDIST_KP * raw_d + CLASS_2xDIST_KC;
  }
  memset(ETALON_LUT, 0, sizeof(ETALON_LUT));
  for (int raw_d = 0; raw_d < ETALON_DIST_MAX; raw_d++)
  {
    int d2_lower = (raw_d * CLASS_2xDIST_KP) + CLASS_2xDIST_KC - parameters_conf.etalon_dist_thresh + 1;
    int d2_upper = (raw_d * CLASS_2xDIST_KP) + CLASS_2xDIST_KC + parameters_conf.etalon_dist_thresh;
    for (int dd = MAX(0, d2_lower); dd < MIN(ETALON_2xDIST_MAX, d2_upper); dd++)
    {
      ETALON_LUT[raw_d][dd] = 1;
    }
  }
  // float ratio_thresh = expf(parameters_conf.yy_ref_k2);
  // memset(RRATIO_LUT, 0, sizeof(RRATIO_LUT));
  // for (int dc = 0; dc < parameters_conf.spad_probe_max_signal; dc++) {
  //   for (int sig = 0; sig < parameters_conf.spad_probe_max_signal; sig++) {
  //     float ratio_dc = parameters_conf.spad_probe_max_signal - dc;
  //     float ratio_sig = parameters_conf.spad_probe_max_signal - sig;
  //     if (ratio_dc / ratio_sig > ratio_thresh) {
  //       RRATIO_LUT[dc][sig] = true;
  //     }
  //   }
  // }
}

u8 computeRetroType(
  const struct spad_gen2_range_pixel *pixel,
  u16 pos_a, u16 peak_inten_a,
  u16 pos_b, u16 peak_inten_b,
  float dist_thresh, float int_thresh,
  float *distp, bool *retro_en)
{
  float C0, C1, DA;
  u16 D, D_2, bc, A;

  u8 type = 0;

  if (pixel->echo[0].valid == 0 || pos_a == 0)
    return type;

  D = pos_a;
  DA = B2_RAW2NROM_CONV[D];

// Near distance 0-10m

  if (retro_en[0] && DA >= 0
      && DA < parameters_conf.yy_ref_k1
      && peak_inten_a > parameters_conf.yy_ref_c) {
    type = STRONG_RETRO;
    *distp = DA;
    return type;
  }

  // Near distance ref_pulse_dist_start - ref_pulse_dist_end
  if (retro_en[0] && DA >= parameters_conf.ref_pulse_dist_start
      && DA < parameters_conf.ref_pulse_dist_end
      && peak_inten_a > parameters_conf.yy_ref_k2) {
    type = STRONG_RETRO;
    *distp = DA;
    return type;
  }

  // Long distance > img_pulse_dist
  bc = pixel->sum_bi + pixel->bn;
  A = peak_inten_a;

  if (retro_en[1] && DA >= parameters_conf.img_pulse_dist) {
    C1 = A * AST_RAW2SCALE2_CONV[D];

    if (C1 > AST_RAW2YY2_CONV[D]) {
      type |= STRONG_RETRO;
      *distp = DA;
      return type;
     } 
    // else if (C1 > AST_RAW2YY0_CONV[D]) {
    //   type |= (DA > 120.0f ? STRONG_RETRO : WEAK_RETRO);
    //   *distp = DA;
    //   return type;
    // }
  }

  // 2x distance classification within 20m 
  // if (retro_en[2] && DA < 20 && !(type & WEAK_RETRO) &&
  //     A > parameters_conf.etalon_int_thresh - bc &&
  //     (peak_inten_b - bc) > int_thresh * A)
  // {
  //   u16 p_lo, p_hi;

  //   if (pos_a > pos_b) {
  //     p_lo = pos_b;
  //     p_hi = pos_a;
  //   } else {
  //     p_lo = pos_a;
  //     p_hi = pos_b;
  //   }

  //   if (p_lo < ETALON_DIST_MAX && p_hi < ETALON_2xDIST_MAX && ETALON_LUT[p_lo][p_hi]) {
  //     type |= STRONG_RETRO;
  //     *distp = DA;
  //     return type;
  //   }
  // }

  return type;
}


/// @brief Bisect right impl for finding index `i` so that `a[i:] >= x` in sorted array
/// @param a sorted array of float elements
/// @param x target value
/// @param lo search start index
/// @param hi search end index
/// @return the first index with value greater than or equal to x (a[:i] < x, a[i:] >= x)
static inline int bisearch(const float *a, float x, int lo, int hi) {
  while (lo < hi) {
    int mid = (lo + hi) / 2;

    if (a[mid] < x)
      lo = mid + 1;
    else
      hi = mid;
  }

  return lo;
}

static u8 calculateMaxPower(u8 type, float distance)
{
  const float *lut;
  // type is assumed > 0
  // 0 is weak_retro_table, 1 is strong_retro_table, 2 is adaptive_power_table 
  // all small retro = weak_table, strong + large = strong, weak + large = weak_table, adp_pwr = adp_pwr_table
  int index, t = (type & SMALL_RETRO) ? 0 : (type & STRONG_RETRO) ? 1 : 0;
  lut = MP_DST_LUTs[t];

  index = bisearch(lut, distance, 0, 32);

  if (index >= MAX_POWER_LEVEL)
    index = MAX_POWER_LEVEL - 1;

  return (u8)index;
}

static void mapPixelMaxPowersToLaserMaxPowers(
  const u8 *pxl_max_pwrs, u8 *laser_max_pwrs, int laser_count
)
{
  // calculate max power for each laser using `txc2rxc_mapping`
  for (int i = 0; i < laser_count; i++) {
    u8 laser_maxpwr = MAX_POWER_LEVEL - 1;
    u8 border_laser_maxpwr = MAX_POWER_LEVEL - 1;
    const Tx2RxMapEntry *e = &tx2rx_fast_map.entries[i];

    for (u32 q = 0; q < e->count; q++) {
      u8 mp = pxl_max_pwrs[e->pix_ids[q]];

      if (laser_maxpwr > mp)
        laser_maxpwr = mp;
    }

    for (u32 b = 0; b < e->border_count; b++) {
      u8 bmp = pxl_max_pwrs[e->border_pix_ids[b]];

      if (border_laser_maxpwr > bmp)
        border_laser_maxpwr = bmp;
    }

    u8 bd_max_pwr = border_laser_maxpwr + parameters_conf.border_pxl_pl_offset;

    // laser_maxpwr is 31 max, so min possible value is 31
    laser_max_pwrs[i] = MIN(laser_maxpwr, bd_max_pwr);
  }
}

static u32 max_power_delayed_buffer[MAX_POWER_DELAY_BUF_COUNT * DELAY_BUF_ITEM_SIZE];
static u32 *max_power_delayed[MAX_POWER_DELAY_BUF_COUNT];

const static int MaxPowerDelaySizemask = MAX_POWER_DELAY_BUF_COUNT - 1;

static void DelayBufferInit(void)
{
  for (u32 i = 0; i < MAX_POWER_DELAY_BUF_COUNT * DELAY_BUF_ITEM_SIZE; i++) {
    max_power_delayed_buffer[i] = 0x1f1f1f1f; // all max power 31
  }

  for (int i = 0; i < MAX_POWER_DELAY_BUF_COUNT; i++) {
    // STDV max 40 lasers * 5 bits = 200 bits.  
    // 30 bits (per u32) / 5 bits * 7 = 42 lasers (210 bits)
    max_power_delayed[i] = &max_power_delayed_buffer[i * DELAY_BUF_ITEM_SIZE];
  }
}

void DequesInit(void)
{
  for (int i = 0; i < LASER_COUNT; i++) {
    DequeNew(&deques[i], &deq_data_buf[i * WINDOW_MAX_SIZE], WINDOW_MAX_SIZE);
  }

  // Used as index
  sweep_ssync_count = 0;
}

void retroClassficationInit(void)
{
  clustering_init();
  DelayBufferInit();
  DequesInit();
}

void buildFastChnlMapsImpl(void) {
  memset(&tx2rx_fast_map, 0, sizeof(tx2rx_fast_map));

  for (int pxl = 0; pxl < GEN2_PIXEL_PER_SCAN; pxl++)
  {
    u8 laser_id = a53_ipc_shm.syscfg.pixel2laser_map[pxl];

    if (laser_id >= LASER_COUNT)
      laser_id = LASER_COUNT - 1;

    Tx2RxMapEntry *te = &tx2rx_fast_map.entries[laser_id];
    te->pix_ids[te->count++] = pxl;
  }

  for (int lid = 0; lid < LASER_COUNT; lid++)
  {
    Tx2RxMapEntry *te = &tx2rx_fast_map.entries[lid];
    u16 lower_pxl = te->pix_ids[0];
    u16 upper_pxl = te->pix_ids[te->count];

    for (int c = 0; c < a53_ipc_shm.syscfg.pxl_overlap_count; c++) {
      if (lower_pxl - c > 0)
        te->border_pix_ids[te->border_count++] = lower_pxl - c;

      if (upper_pxl + c < GEN2_PIXEL_PER_SCAN)
        te->border_pix_ids[te->border_count++] = upper_pxl + c;
    }
  }
}

void buildFastChnlMaps(void) {
  buildFastChnlMapsImpl();
}

static void MaxPowerDelayShift(const u32 *new_max_power, int count)
{
  u32 *tail = max_power_delayed[MAX_POWER_DELAY_BUF_COUNT - 1];

  for (int i = MAX_POWER_DELAY_BUF_COUNT - 1; i > 0; i--) {
    max_power_delayed[i] = max_power_delayed[i - 1];
  }

  max_power_delayed[0] = tail;

  memcpy(tail, new_max_power, count * sizeof(new_max_power[0]));
}

int px_type_index = 0;
int pixel_type_ring_w_nowrap = 0;

int computePixelTypes(const struct spad_gen2_range_pixel *pixels, int pixel_count,
                      u8 *types, float *dists, u16 *raw_dists, bool *any_retro)
{
  assert(pixel_count == GEN2_PIXEL_PER_SCAN);

  u8 objtype;
  u8 type_all = 0;

  for (int i = 0; i < pixel_count; i++)
  {
    uint16_t peak_inten_a = pixels[i].echo[0].peak_inten & 0x3FF;
    uint16_t peak_dist_a = (pixels[i].echo[0].hf_start_i << 4) | pixels[i].echo[0].hf_start_f;

    uint16_t peak_inten_b = pixels[i].echo[1].peak_inten & 0x3FF;
    uint16_t peak_dist_b = (pixels[i].echo[1].hf_start_i << 4) | pixels[i].echo[1].hf_start_f;

    objtype = computeRetroType(&pixels[i], peak_dist_a, peak_inten_a,
                               peak_dist_b, peak_inten_b,
                               parameters_conf.etalon_dist_thresh,
                               parameters_conf.etalon_int_ratio, &dists[i], parameters_conf.retro_en);
    types[i] = objtype;
    raw_dists[i] = peak_dist_a;
    type_all |= objtype;
  }

  *any_retro = (type_all & ALL_RETRO) != 0;

  return 0;
}

void copyDelayedMaxPowerLevels(u8 *laser_max_powers, int delay)
{
  memcpy(
    laser_max_powers,
    max_power_delayed[delay & MaxPowerDelaySizemask],
    LASER_COUNT
  );
}

const u8 rank2type[] = { 0, SMALL_RETRO, STRONG_RETRO, STRONG_RETRO | SMALL_RETRO };

static inline int getTypeRank(u8 type) {
  type &= STRONG_OR_SMALL_RETRO;
  return (type & STRONG_RETRO) | ((type & SMALL_RETRO) >> 3);
}

/// @brief Compute max power levels for each laser based on the types and distances of its corresponding pixels and border pixels.
/// @param types the retro types of each pixel in the current scan
/// @param dists the distances of each pixel in the current scan
/// @param laser_powers output max power level for each laser, with size of LASER_COUNT
void computeLaserPowersFast(const u8 *types, const float *dists,
                                   u8 *laser_powers)
{
  for (int i = 0; i < LASER_COUNT; i++) {
    u8 max_rank = 0, laser_px_type;
    float min_dist = 2000.0f;
    const Tx2RxMapEntry *e = &tx2rx_fast_map.entries[i];
    u8 pre_power_1, pre_power_2;

    for (u32 q = 0; q < e->count; q++) {
      int pix_id = e->pix_ids[q];
      u8 type_rank = getTypeRank(types[pix_id]);
      float dist = dists[pix_id];

      if (type_rank > max_rank || (type_rank == max_rank && dist < min_dist)) {
        max_rank = type_rank;
        min_dist = dist;
      }
    }

    laser_px_type = rank2type[max_rank];

    pre_power_1 = laser_px_type == 0 ? MAX_POWER_LEVEL - 1 : calculateMaxPower(laser_px_type, min_dist);

    // border pixels
    u8 border_max_type = 0;
    float border_min_dist = 0.0f;
    for (u32 b = 0; b < e->border_count; b++) {
      int pix_id = e->border_pix_ids[b];
      u8 type_rank = getTypeRank(types[pix_id]);
      float dist = dists[pix_id];

      if (type_rank > border_max_type || (type_rank == border_max_type && dist < border_min_dist)) {
        border_max_type = type_rank;
        border_min_dist = dist;
      }
    }

    laser_px_type = rank2type[border_max_type];
    pre_power_2 = laser_px_type == 0 ? MAX_POWER_LEVEL - 1 : calculateMaxPower(laser_px_type, border_min_dist);
    pre_power_2 += parameters_conf.border_pxl_pl_offset;

    laser_powers[i] = MIN(pre_power_1, pre_power_2);
  }
}

void computeLaserMaxPowerLevels(const u8 *types, float *dists,
                                bool any_retro, int pixel_count, u8 *laser_max_powers, int delay)
{

  computeLaserPowersFast(types, dists, pre_max_powers);

  // for (int i = 0; i < pixel_count; i++) {
  //   probing_max_powers[i] = types[i] == 0 ? 31 : calculateMaxPower(types[i], dists[i]);
  // }

  // mapPixelMaxPowersToLaserMaxPowers(probing_max_powers, pre_max_powers, LASER_COUNT);

  // sliding window min power
  for (int i = 0; i < LASER_COUNT; i++) {
    laser_max_powers[i] =
      (u8)WindowedMinAdd(&deques[i],
                         sweep_ssync_count,
                         pre_max_powers[i],
                         delay > parameters_conf.max_power_delay_exit_padding / 2 ?
                         parameters_conf.max_power_delay_exit_padding :
                         parameters_conf.max_power_delay_exit_padding / 2);
  }

  // increment the ssync count, it will be reset to 0 on mirror direction change
  sweep_ssync_count++;

  MaxPowerDelayShift((const u32 *)laser_max_powers, DELAY_BUF_ITEM_SIZE);
}
