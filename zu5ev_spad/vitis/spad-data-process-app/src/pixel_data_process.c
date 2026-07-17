
#include <spad_format.h>
#include <stdbool.h>
#include <string.h>
#include <math.h>
#include "xil_cache.h"
#include "intensity_lut.h"
#include "inter_processor.h"
#include "clustering.h"
#include "spad_format.h"
#include "pixel_ipc_data.h"
#include "sys_config_copy.h"

#define ECHO_DISTMODEL_ENABLE 1

#define WEAK_RETRO        0x01
#define STRONG_RETRO      0x02
#define ALL_RETRO         0x03
#define ADAPTIVE_POWER    0x04
#define SMALL_RETRO       0x08

#define ANY_RETRO_TYPE(t)    (((t) & ALL_RETRO) != 0)
#define STRONG_RETRO_TYPE(t) (((t) & STRONG_RETRO) != 0)

#define MAX(a, b)      ((a) > (b) ? (a) : (b))
#define MIN(a, b)      ((a) < (b) ? (a) : (b))

#define SMAX_LEN  (37)
#define SAMB_LEN  SAMB_CUTOFF
#define SRAW_LEN  (512)

// #define INTERF_BITS_WORDS ((SMAX_LEN*SAMB_LEN*SRAW_LEN+31)/32)

struct spad_gen2_echo ZERO_ECHO = { 0 };

// u32 interf_bits[INTERF_BITS_WORDS];

static inline uint8_t is_quadratic_inteference(u16 Samb, u16 Sraw, u16 Smax)
{
  if (Samb > SAMB_CUTOFF) {
    return 0;
  }

  // If number of spad pixels change there could be out of bounds access to LUT, need to revisit the logic then
  u16 threshold =
      LUT_interfDecision[(Smax >> 1) * LUT_AMBIENT_LEN + (Samb >> 1)];
  return (Sraw < threshold);
}

// // init interf_bits[..] bit vector
// static void quadratic_interference_init(void)
// {
//   memset(interf_bits, 0, sizeof(interf_bits));
//   for (int i = 0; i < SAMB_LEN; i++) {
//     for (int j = 0; j < SRAW_LEN; j++) {
//       for (int k = 0; k < SMAX_LEN; k++) {
//         if (is_quadratic_inteference(i, j, k) != 0) {
//           int pos = (i * SRAW_LEN + j) * SMAX_LEN + k;
//           interf_bits[pos >> 5] |= 1u << (pos & 31);
//         }
//       }
//     }
//   }
// }

// static inline uint8_t is_interference_bit(u16 Samb, u16 Sraw, u16 Smax)
// {
//   int pos = (Samb * SRAW_LEN + Sraw) * SMAX_LEN + Smax;
//   return (interf_bits[pos >> 5] >> (pos & 31)) & 1;
// }

#define DST2THRESH_TABLE_SIZE  (1<<15)
static u16 DST2THRESH_TABLE[DST2THRESH_TABLE_SIZE] __aligned(64);

void dst2thresh_table_update(void) {
  memset(DST2THRESH_TABLE, 0, sizeof(DST2THRESH_TABLE));
  u16 tabsize = MIN(DST2THRESH_TABLE_SIZE, dps_sysconf.softmask_cutoff);

  for (u16 d = 0; d < tabsize; d++) {
    int x = dps_sysconf.softmask - dps_sysconf.peak_min * d / 1000;
    if (x < 0)
      x = 0;
    DST2THRESH_TABLE[d] = (u16)x;
  }
}

static void pixel_data_buffers_init(void)
{
  memset(&pixel_ipc_ring, 0, sizeof(pixel_ipc_ring));
}

void pixel_processinit(void)
{
  // all process data initialization here
  pixel_data_buffers_init();
  clustering_init();
  // quadratic_interference_init();
}

static inline u32 calculate_gen2_echo_distance(const struct spad_gen2_echo *echo) {
  if (!echo->valid)
    return 0;

  s32 p = (echo->hf_start_i << 4) | echo->hf_start_f;

  p -= dist_correction_table[echo->peak_inten & 0x3ff];

  return (u32)p;
}

static inline u16 gen2_get_peak_amp(const struct spad_gen2_range_pixel *pxl, int e)
{
  return pxl->echo[e].peak_inten & 0x3FF;
}

extern const struct spad_gen2_ambient_dma *gen2_main_ambient_data;
extern const struct spad_gen2_ambient_dma *gen2_prob_ambient_data;

static inline const u16 *gen2_main_ambvals()
{
  // return gen2_ambient_data_dbufs[gen2_ambdata_dbuf_r].ambvalues;
  return gen2_main_ambient_data->ambvalues;
}

static inline const u16 *gen2_prob_ambvals()
{
  // return gen2_ambient_data_dbufs[gen2_ambdata_dbuf_r].ambvalues;
  return gen2_prob_ambient_data->ambvalues;
}

/// @brief encoder direction - 0: left to right, 1: right to left, 2: initial
static u32 encoder_direction = 2;
static int encoder_sign = 0;
static int px_type_index = 0;
static int mssync_index = 0;

static inline bool is_encoder_direction_changed(u32 direction) {
  bool flip = encoder_direction != direction;
  encoder_direction = direction;
  encoder_sign = direction == 0 ? 1 : -1;
  return flip;
}

static inline u32 calculate_fast_distance(const struct spad_gen2_echo *echo) {
  if (!echo->valid)
    return 0;

  return (echo->hf_start_i << 4) | echo->hf_start_f;
}

static inline int first_valid_echo(
  const struct spad_gen2_range_pixel *pixel, int beg, u16 A, u16 B,
  const struct spad_gen2_echo **out_echo
) {
  int i;
  u16 dst;
  const struct spad_gen2_echo *echo;

  for (i = beg; i < ECHO_PER_PIXEL; i++) {
    echo = &pixel->echo[i];

    dst = calculate_fast_distance(echo);

    // softmask -> A
    // peak_min -> B
    if (DST2THRESH_TABLE[dst] < echo->peak_inten) {
      *out_echo = echo;
      break;
    }
  }

  return i;
}

// ========================================================================================
//      STDV V4
// ========================================================================================

// Assume cannot have more than one retro per laser
static RetroCluster retro_clusters[LASER_COUNT];

static u16 pixel_fwhm[GEN2_PIXEL_PER_SCAN];

static u16 *px_distances_a;
static u16 *px_distances_b;
static u16 *px_intensities_a;
static u16 *px_intensities_b;
static u8 *px_interferences_a;
static u8 *px_interferences_b;
static u8 *px_types;

static int ZEROS[GEN2_PIXEL_PER_SCAN] = { 0 };
static const int *presum_beg = ZEROS;
static const int *presum_end = ZEROS;
static int encoder_buffers[2][2048];
static int probe_to_main_delay = 10;

static const u8 TYPE_ZEROS[GEN2_PIXEL_PER_SCAN] = { 0 };

static int presums[2048][GEN2_PIXEL_PER_SCAN];
static u8 pxltypes[GEN2_PIXEL_PER_SCAN];

static Gen2ClusterInfo clussinfo;

static inline void apply_swap_logic(int idx, u16 mindist, u16 maxdist, u16 fwmh_c) {
    if (pixel_fwhm[idx] < fwmh_c &&
        px_distances_a[idx] > mindist &&
        px_distances_a[idx] < maxdist)
    {
        px_distances_a[idx] = px_distances_b[idx];
        px_intensities_a[idx] = px_intensities_b[idx];
        px_distances_b[idx] = 0;
        px_intensities_b[idx] = 0;
        px_interferences_a[idx] = px_interferences_b[idx];
    }
}

static void fixPixelsFWHM(const Gen2ClusterInfo *clussinfo)
{
  int top_px, bottom_px;
  int mirror_top_px, mirror_bottom_px;
  u16 mindist, maxdist;
  u16 nb_count, delta_d, fwmh_c;
  const ClusterInfo *clusinfo;
  u16 mid;

  for (int i = 0; i < clussinfo->clus_info_count; i++)
  {
    clusinfo = &clussinfo->clus_info[i];
    mid = (clusinfo->pix_start + clusinfo->pix_end) / 2;

    if (clusinfo->is_small)
    {
      // Small retro cluster, use small retro parameters
      nb_count = dps_sysconf.small_retro_neighbor_count;
      delta_d = dps_sysconf.small_retro_delta_d;
      fwmh_c = dps_sysconf.small_retro_fwhm_c;
    } else
    {
      // Big retro cluster, use big retro parameters
      nb_count = dps_sysconf.big_retro_neighbor_count;
      delta_d = dps_sysconf.big_retro_delta_d;
      fwmh_c = dps_sysconf.big_retro_fwhm_c;
    }

    top_px = clusinfo->pix_start > nb_count ? clusinfo->pix_start - nb_count : 0;
    bottom_px = MIN(clusinfo->pix_end + nb_count + 1, GEN2_PIXEL_PER_SCAN);

    mindist =
      MAX(px_distances_a[mid] - delta_d, 0);

    maxdist =
      px_distances_a[mid] + delta_d;

    mirror_top_px = GEN2_PIXEL_PER_SCAN - top_px;
    mirror_bottom_px = GEN2_PIXEL_PER_SCAN - bottom_px;

    int overlap_start = MAX(clusinfo->pix_start, mirror_bottom_px);
    int overlap_end = MIN(clusinfo->pix_end, mirror_top_px);
    bool has_overlap = overlap_start <= overlap_end;

    for (int j = top_px; j < clusinfo->pix_start; j++) {
      apply_swap_logic(j, mindist, maxdist, fwmh_c);
    }
    for (int j = clusinfo->pix_end + 1; j < bottom_px; j++) {
      apply_swap_logic(j, mindist, maxdist, fwmh_c);
    }

    if (!has_overlap) {
      for (int j = mirror_bottom_px; j < mirror_top_px; j++) {
        apply_swap_logic(j, mindist, maxdist, fwmh_c);
      }
    } else {
      if (mirror_bottom_px < overlap_start) {
        for (int j = mirror_bottom_px; j < overlap_start; j++) {
          apply_swap_logic(j, mindist, maxdist, fwmh_c);
        }
      }
      if (overlap_end < mirror_top_px) {
        for (int j = overlap_end; j < mirror_top_px; j++) {
          apply_swap_logic(j, mindist, maxdist, fwmh_c);
        }
      }
    }

    // for (int i = top_px; i < clusinfo->pix_start; i++)
    // {
    //   if (pixel_fwhm[i] < fwmh_c &&
    //       px_distances_a[i] > mindist &&
    //       px_distances_a[i] < maxdist)
    //   {
    //     px_distances_a[i] = px_distances_b[i];
    //     px_intensities_a[i] = px_intensities_b[i];
    //     px_distances_b[i] = 0;
    //     px_intensities_b[i] = 0;
    //     px_interferences_a[i] = px_interferences_b[i];
    //   }
    // }

    // for (int i = clusinfo->pix_end + 1; i < bottom_px; i++)
    // {
    //   if (pixel_fwhm[i] < fwmh_c &&
    //       px_distances_a[i] > mindist &&
    //       px_distances_a[i] < maxdist)
    //   {
    //     px_distances_a[i] = px_distances_b[i];
    //     px_intensities_a[i] = px_intensities_b[i];
    //     px_distances_b[i] = 0;
    //     px_intensities_b[i] = 0;
    //     px_interferences_a[i] = px_interferences_b[i];
    //   }
    // }
  }
}

static inline bool isStrongPixelFixable(int px, u8 type) {
  if (px_distances_b[px] == 0)
    return false;

  // bool isbig = (type & SMALL_RETRO) == 0 && ANY_RETRO_TYPE(type);
  bool isbig = (type & STRONG_RETRO) != 0;
  bool near_sec_ret = px_distances_a[px] > px_distances_b[px] && px_distances_a[px] - px_distances_b[px] > 100;

  return isbig && near_sec_ret;
}

static void fixStrongRetroPixels(const u8 *types, const Gen2ClusterInfo *clussinfo)
{
  for (int i = 0; i < clussinfo->clus_info_count; i++)
  {
    const ClusterInfo *clusinfo = &clussinfo->clus_info[i];

    for (int pix = clusinfo->pix_start; pix <= clusinfo->pix_end; pix++)
    {
      if (isStrongPixelFixable(pix, types[pix]))
      {
        px_distances_a[pix] = px_distances_b[pix];
        px_intensities_a[pix] = px_intensities_b[pix];
        px_distances_b[pix] = 0;
        px_intensities_b[pix] = 0;
        px_interferences_a[pix] = px_interferences_b[pix];
      }
    }
  }
}

void computePresums(u8 *types, int ring_w)
{
  if (ring_w >= 2048)
    ring_w = 2047;

  int *current_presum = presums[ring_w];
  int *prev_presum = ring_w > 0 ? presums[ring_w - 1] : ZEROS;

  for (int i = 0; i < GEN2_PIXEL_PER_SCAN; i++) {
    current_presum[i] = prev_presum[i] + ((types[i] & ALL_RETRO) != 0);
  }
}

// Function to find the closest value in a sorted array
static int findClosestValue(const int *nums, int count, int target) {
  if (target <= nums[0])
    return 0;

  if (target >= nums[count - 1])
    return count - 1;

  int low = 0, high = count - 1, mid = low;

  while (low < high) {
    mid = low + (high - low) / 2;

    if (nums[mid] == target)
      return mid;

    // If target is less than array element, then search in left
    if (target < nums[mid]) {
      // If target is greater than previous to mid, return the closest of two
      if (mid > 0 && target > nums[mid - 1])
        return (abs(nums[mid] - target) < abs(nums[mid - 1] - target)) ? mid : mid - 1;

      high = mid;
    } else {
      // If target is less than next to mid, return the closest of two
      if (mid < count - 1 && target < nums[mid + 1])
        return (abs(nums[mid] - target) < abs(nums[mid + 1] - target)) ? mid : mid + 1;

      low = mid + 1;
    }
  }

  // Only single element left after search
  return mid;
}

int computeProbeToMainDelay(int encoder, u32 direction, int index)
{
  int delay = dps_sysconf.prob_main_line_delay;

  if (index >= 2048)
    return delay;

  encoder_buffers[direction][index++] = encoder;

  if (index >= delay && dps_sysconf.spad_trg_roi_enable != 0)
  {
    const int target_encoder = encoder -
      dps_sysconf.roi_prob_main_line_delay * dps_sysconf.spad_trg_enc_incr_roi;
    const int *encoders = encoder_buffers[direction];
    // assume the offset won't be more than 64 lines
    const int num_encoders = MIN(index, 64);
    int pos = findClosestValue(&encoders[index - num_encoders], num_encoders, target_encoder);
    delay = num_encoders - 1 - pos;
  }

  return delay;
}


/// @brief Fill in the points in packet buffer and return if this packet is full or not
/// @param fslb pointer to a FragmentedStdvLinkBuffer
/// @param data pointer to a DMA buffer
/// @param len length of given buffer
/// @return true if full 192 pixel id is seen, otherwise false
bool processRawPixels(const struct spad_gen2_range_dma *ranging_data,
                      PixelIpcData *pxdata)
{
  const struct spad_gen2_range_pixel *pixel;

  bool last_dma_in_batch = ranging_data->pixels[0].id ==
    (GEN2_PIXEL_PER_SCAN - GEN2_PIXEL_PER_LINE);

  static bool any_retro;

  u16 peak_inten_a, peak_inten_b;

  const u8 *main_pix_types;

  int line = ranging_data->pixels[0].id / GEN2_PIXEL_PER_LINE;
  int offset = line * 4;

  pxdata->laser_powers[offset + 0] = ranging_data->mixed.power0;
  pxdata->laser_powers[offset + 1] = ranging_data->mixed.power1;
  pxdata->laser_powers[offset + 2] = ranging_data->mixed.power2;
  pxdata->laser_powers[offset + 3] = ranging_data->mixed.power3;

  bool single_laser_mode = dps_sysconf.single_laser_col_enable != 0;
  bool main_ssync = ranging_data->mixed.ssync_type != 0;
  bool ismain = single_laser_mode || main_ssync;
  bool ambval_enabled = dps_sysconf.ambient_data_pkts_enabled != 0;

  if (ranging_data->pixels[0].id == 0) {
    if (is_encoder_direction_changed(ranging_data->mixed.enc_dir))
    {
      mssync_index = 0;
      px_type_index = 0;
    } else {
      mssync_index++;
      px_type_index = (px_type_index + 1) % PIXEL_TYPES_RING_DEPTH;
    }

    any_retro = false;

    px_distances_a = pxdata->distances_a;
    px_distances_b = pxdata->distances_b;
    px_intensities_a = pxdata->intensities_a;
    px_intensities_b = pxdata->intensities_b;
    px_interferences_a = pxdata->interferences_a;
    px_interferences_b = pxdata->interferences_b;
    px_types = pxdata->pixel_types;

    const u32 encoder = (ranging_data->encoder & 0xFFFFF);

    probe_to_main_delay = computeProbeToMainDelay(
      encoder_sign * encoder,
      encoder_direction,
      mssync_index
    );

    pxdata->encoder = encoder;
    pxdata->encoder_direction = ranging_data->mixed.enc_dir;
    pxdata->ambient_enabled = ambval_enabled ? 1 : 0;
    pxdata->timestamp = ranging_data->timestamp;

    Xil_DCacheInvalidateRange((INTPTR)&pixel_types_ring[px_type_index],
                              sizeof(pixel_types_ring[px_type_index]));

    computePresums(pixel_types_ring[px_type_index].types, mssync_index);

    const int bufsize = dps_sysconf.small_retro_entry_padding;
    const int delay = dps_sysconf.prob_main_line_delay;

    int beg = mssync_index - delay - bufsize;

    if (beg < 0) beg = 0;

    int end = mssync_index - delay + bufsize;

    if (end > mssync_index) end = mssync_index;

    presum_beg = presums[beg];
    presum_end = presums[end];
  }

  // This is main line and type from probe is ready to assign main type
  bool prob2main_label = ismain && (mssync_index >= probe_to_main_delay);

  // Seek into delayed line from probe
  int main_pxtype_index = (px_type_index + PIXEL_TYPES_RING_DEPTH - probe_to_main_delay) % PIXEL_TYPES_RING_DEPTH;

  main_pix_types = prob2main_label ? pixel_types_ring[main_pxtype_index].types : TYPE_ZEROS;

  u8 type, pxltype;
  u16 px_id;

  const struct spad_gen2_echo *echo_a, *echo_b;
  int echo_index;

  for (u16 i = 0, q = ranging_data->pixels[0].id;
       i < GEN2_PIXEL_PER_LINE; ++i, ++q)
  {
    pixel = &(ranging_data->pixels[i]);
    echo_a = &ZERO_ECHO;
    echo_b = &ZERO_ECHO;
    echo_index = first_valid_echo(pixel, 0, dps_sysconf.softmask, dps_sysconf.peak_min, &echo_a);

    if (echo_index == 0) {
      px_distances_a[q] = calculate_gen2_echo_distance(echo_a);
      px_intensities_a[q] = echo_a->peak_inten;
      first_valid_echo(pixel, echo_index + 1, dps_sysconf.softmask, dps_sysconf.peak_min, &echo_b);
      px_distances_b[q] = calculate_gen2_echo_distance(echo_b);
      px_intensities_b[q] = echo_b->peak_inten;
      u16 Samb = pixel->sum_bi + pixel->bn;
      px_interferences_a[q] = is_quadratic_inteference(
        Samb,
        px_intensities_a[q],
        echo_a->interference_peak_amp
      );
      px_interferences_b[q] = is_quadratic_inteference(
        Samb,
        px_intensities_b[q],
        echo_b->interference_peak_amp
      );
    } else {
      px_distances_a[q] = 0;
      px_intensities_a[q] = 0;
      px_distances_b[q] = 0;
      px_intensities_b[q] = 0;
      px_interferences_a[q] = 0;
      px_interferences_b[q] = 0;
    }

    type = main_pix_types[q];

    pxltype = presum_end[q] - presum_beg[q] > 0 ?
      (type | SMALL_RETRO | WEAK_RETRO) : type;

    pxltypes[q] = pxltype;
    px_types[q] = type;

    any_retro = any_retro || (pxltype != 0);

    pixel_fwhm[q] =
      ((echo_a->hf_end_i << 4) | echo_a->hf_end_f) -
      ((echo_a->hf_start_i << 4) | echo_a->hf_start_f);
  }

  if (last_dma_in_batch) {
    if (any_retro) {
      Xil_DCacheInvalidateRange((INTPTR)&pixel_dists_ring[main_pxtype_index],
                                sizeof(pixel_dists_ring[main_pxtype_index]));

      float ddelta_max = dps_sysconf.cluster_merge_max_dist_delta / 1000.0f;
      float vsize_max = dps_sysconf.cluster_merge_max_vsize * 1.0f;
      float dist_cutoff = dps_sysconf.small_retro_dist_cutoff / 1000.0f;

      int num_clusters = clustering_findall(retro_clusters,
                                            LASER_COUNT,
                                            pixel_dists_ring[main_pxtype_index].distances,
                                            pxltypes,
                                            GEN2_PIXEL_PER_SCAN,
                                            dps_sysconf.retro_max_px_gap,
                                            ddelta_max,
                                            vsize_max);

      clustering_classify_size(retro_clusters, num_clusters,
                               pxltypes,
                               &clussinfo,
                               dist_cutoff,
                               dps_sysconf.small_retro_max_span);

      fixPixelsFWHM(&clussinfo);

      fixStrongRetroPixels(pxltypes, &clussinfo);
    }
  }

  return last_dma_in_batch;
}
