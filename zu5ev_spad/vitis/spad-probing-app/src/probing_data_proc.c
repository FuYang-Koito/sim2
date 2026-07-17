
#include <stdbool.h>
#include <string.h>
#include "xil_types.h"
#include "utils.h"
#include "probing_data_proc.h"
#include "charge_control.h"
#include "inter_processor.h"
#include "retro_classification.h"
#include "xil_cache.h"

#define LASER_COUNT                   38
#define SONY_IMX479_PIXEL_PER_SCAN    520

static struct spad_gen2_range_pixel pixels[GEN2_PIXEL_PER_SCAN];

static u8 laser_max_power_levels[ALIGNED_LASER_COUNT] __aligned(4);

static u32 prev_enc_dir = 2;
static int hdir = 1;

int h_enc_data[65536];
int h_enc_count = 0;

// Function to find the closest value in a sorted array
int search_closest(const int *nums, int count, int target) {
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

extern int px_type_index;
extern int pixel_type_ring_w_nowrap;

static float pxldists[GEN2_PIXEL_PER_SCAN];

// Assume cannot have more than one retro per laser
static RetroCluster final_clusters[LASER_COUNT];

static Gen2ClusterInfo clussinfo;

static void pixel_types_cleanup(u8 *types, int count)
{
  for (int i = 0; i < count; i++) {
    u8 t = types[i];

    if ((t & SMALL_RETRO) != 0) {
      types[i] = t & ~STRONG_RETRO;
    }
  }
}

/// @brief Function to process only probing MIPI CSI2 data from DMA
/// @param ranging_data pointer to a DMA data (52 pixels) for Gen2 probing data
/// @return 0 if succeed else it is error code
int process_probing_data(const struct spad_gen2_range_dma *ranging_data)
{
  u32 offset = ranging_data->pixels[0].id;

  bool last_buffer_in_batch = ranging_data->pixels[GEN2_PIXEL_PER_LINE - 1].id ==
    SONY_IMX479_PIXEL_PER_SCAN - 1;

  memcpy(&pixels[offset], ranging_data->pixels, sizeof(ranging_data->pixels));

  if (last_buffer_in_batch) {
    bool flip_dir = prev_enc_dir != ranging_data->mixed.enc_dir;

    // Reset deques to start a new frame (sliding window start over from clean state)
    if (flip_dir) {
      prev_enc_dir = ranging_data->mixed.enc_dir;
      DequesInit();
      h_enc_count = 0;
      hdir = prev_enc_dir == 0 ? 1 : -1;
      px_type_index = 0;
      pixel_type_ring_w_nowrap = 0;
    } else {
      px_type_index = (px_type_index + 1) % PIXEL_TYPES_RING_DEPTH;
      pixel_type_ring_w_nowrap++;
    }

    int enc_h = (ranging_data->encoder & 0xFFFFF) * hdir;
    int enc_offset = parameters_conf.max_power_delay * parameters_conf.enc_inc;
    int prob_enc_h = enc_h - enc_offset;

    h_enc_data[h_enc_count++] = enc_h;

    int delay = parameters_conf.max_power_delay;
    bool is_area_valid = h_enc_count >= parameters_conf.max_power_delay;

    // calculate power and send it to autopower
    if (is_area_valid) {
      int n = MIN(h_enc_count, 64);
      int k = search_closest(&h_enc_data[h_enc_count - n], n, prob_enc_h);
      delay = n - 1 - k;
    }

    if (parameters_conf.ff_enabled && is_area_valid) {
      copyDelayedMaxPowerLevels(laser_max_power_levels, delay);
    } else {
      memset(laser_max_power_levels, MAX_POWER_LEVEL - 1, sizeof(laser_max_power_levels));
    }

    ChargeControlWriteLaserPowerLevelClamps(
      XPAR_CHARGE_CONTROL_0_S00_AXI_BASEADDR,
      (const u32 *)laser_max_power_levels,
      ALIGNED_LASER_COUNT / 4
    );

    bool any_retro = false;

    (void)computePixelTypes(
      pixels, GEN2_PIXEL_PER_SCAN, pixel_types_ring[px_type_index].types,
      pxldists, pixel_dists_ring[px_type_index].distances, &any_retro);

    int num_clusters = clustering_findall(final_clusters,
                                          LASER_COUNT,
                                          pixel_dists_ring[px_type_index].distances,
                                          pixel_types_ring[px_type_index].types,
                                          GEN2_PIXEL_PER_SCAN,
                                          parameters_conf.retro_max_px_gap,
                                          clsmerge_ddelta_max,
                                          clsmerge_vsize_max);

    clustering_classify_size(final_clusters, num_clusters,
                             pixel_types_ring[px_type_index].types,
                             &clussinfo,
                             small_retro_dist_cutoff,
                             parameters_conf.small_retro_max_span);

    computeLaserMaxPowerLevels(pixel_types_ring[px_type_index].types, pxldists,
                               any_retro, GEN2_PIXEL_PER_SCAN, laser_max_power_levels, delay);

    // pixel_types_cleanup(pixel_types_ring[px_type_index].types, GEN2_PIXEL_PER_SCAN);

    // flush dcache to allow core_0 to see the data
    Xil_DCacheFlushRange((INTPTR)&pixel_types_ring[px_type_index],
                         sizeof(pixel_types_ring[px_type_index]));

    Xil_DCacheFlushRange((INTPTR)&pixel_dists_ring[px_type_index],
                         sizeof(pixel_dists_ring[px_type_index]));
  }

  return 0;
}
