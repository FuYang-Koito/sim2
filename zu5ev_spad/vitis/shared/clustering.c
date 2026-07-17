
#ifdef __aarch64__

#include <math.h>
#include "clustering.h"

#define MAX(a, b)         ((a) > (b) ? (a) : (b))

#define RAW_DISTANCE_MAX (1 << 16)

#define DIST_RAW2NORM(x)  B2_RAW2NROM_CONV[(int)(x)]

static float B2_RAW2NROM_CONV[RAW_DISTANCE_MAX] __aligned(4);

static double SINE_LUT[GEN2_PIXEL_PER_SCAN] __aligned(8);

static inline float dist_norm_b2(float D) {
  return MAX((D / 16.0f * 150.0f + 1000.0f) * 0.001f, 0.0f);
}

void clustering_init(void) {
  for (int raw_d = 0; raw_d < RAW_DISTANCE_MAX; raw_d++) {
    B2_RAW2NROM_CONV[raw_d] = dist_norm_b2((float)raw_d);
  }

  for (int i = 0; i < GEN2_PIXEL_PER_SCAN; i++) {
    SINE_LUT[i] = sin(DEG2RAD(i * 0.05 / 2.0));
  }
}

int post_merge_groups(const RetroCluster *ins, int count, RetroCluster *outs,
                      int limit_size, float dist_delta_max, float vsize_max);

static inline void cluster_init(RetroCluster *rc, u16 i, u16 dist)
{
  rc->first_pix = i;
  rc->last_pix = i;
  rc->num_retro = 1;
  rc->retro_central_idx = i;
  rc->span = 1;
  rc->distsum = dist;
  rc->distmean = (float)rc->distsum;
}

static inline void cluster_add(RetroCluster *rc, u16 i, u16 dist)
{
  rc->last_pix = i;
  rc->num_retro++;
  rc->distsum += dist;
}

static inline void cluster_end(RetroCluster *rc)
{
  rc->retro_central_idx = (rc->first_pix + rc->last_pix) / 2;
  rc->span = (rc->last_pix - rc->first_pix + 1);
  rc->distmean = ((float)rc->distsum) / rc->num_retro;
}

int clustering_findall(RetroCluster *outs, int max_clusters,
                       const u16 *pixdists, const u8 *types, int pixel_count,
                       u16 max_skip, float ddelta_max, float vsize_max)
{
  static RetroCluster retro_clusters[LASER_COUNT]; // temp. copies

  int rc_idx = 0;
  u16 num_search = 0;
  RetroCluster *rc;
  bool found_retro = false;

  for (int i = 0; i < pixel_count; i++) {
    rc = &retro_clusters[rc_idx];

    if (!found_retro) {
      if (types[i] & ALL_RETRO) {
        // Found first retro point in a group
        found_retro = true;
        num_search = 0;
        cluster_init(rc, i, pixdists[i]);
      }
    } else {
      if (types[i] & ALL_RETRO) {
        // Add point to existing group
        num_search = 0;
        cluster_add(rc, i, pixdists[i]);
      } else {
        if (num_search == max_skip) {
          // Have not found a retro within max_skip points of the last retro
          // End the group
          found_retro = false;
          cluster_end(rc);
          rc_idx++;
          // Make sure we don't overflow the retro_cluster array.  Should not happen
          if (rc_idx == max_clusters)
            break;
        } else {
          // Keep searching for retro
          num_search++;
        }
      }
    }
  }

  // Handle case where retro search is terminated due to reaching last pixel
  if (found_retro) {
    cluster_end(rc);
    rc_idx++;
  }

  int num_clusters =
    post_merge_groups(retro_clusters, rc_idx, outs, 2,
                      ddelta_max, vsize_max);

  return num_clusters;
}

/// @brief Function to estimate the vertial size of a retro cluster
/// @param c pointer to the cluster
/// @return size of the cluster in mm
static inline float estimte_cluster_vsize(const RetroCluster *c) {
  int n = c->span;
  int d = DIST_RAW2NORM(c->distmean) * 1000.0;
  return SINE_LUT[n] * 2.0 * d;
}

/// @brief Check if the retro cluster is likely to be small
/// @param c pointer to the cluster
/// @return true if retro cluster is likely to be small, false otherwise
static inline bool likely_small(const RetroCluster *c, float cutoff) {
  return c->span > 1 || DIST_RAW2NORM(c->distmean) < cutoff;
}

static inline bool same_cluster_check(const RetroCluster *a, const RetroCluster *b,
                                      float dist_delta_max, float vsize_max) {
  float dista = B2_RAW2NROM_CONV[(int)a->distmean];
  float distb = B2_RAW2NROM_CONV[(int)b->distmean];

  // Check if the clusters are close enough in distance
  if (fabsf(dista - distb) > dist_delta_max)
    return false;

  // Check if the clusters are close enough vertically
  int span = b->last_pix - a->first_pix + 1;
  float distmean = (a->distmean + b->distmean) / 2.0f;
  int d = B2_RAW2NROM_CONV[(int)distmean] * 1000.0f;
  float vsize = SINE_LUT[span] * 2.0 * d;

  return vsize < vsize_max;
}

/// @brief Merge multiple clusters int one
/// @param ins input clusters
/// @param n number of clusters to merge
/// @param out output cluster
static void merge_clusters(const RetroCluster *ins, int n, RetroCluster *out) {
  // assert(n > 0);

  u32 distsum = 0;
  u16 num_retro = 0;
  const RetroCluster *c;

  for (int i = 0; i < n; i++) {
    c = &ins[i];
    distsum += c->distsum;
    num_retro += c->num_retro;
  }

  // Update `out` to be the merged cluster
  out->first_pix = ins[0].first_pix;
  out->last_pix = ins[n - 1].last_pix;
  out->num_retro = num_retro;
  out->retro_central_idx = (out->first_pix + out->last_pix) / 2;
  out->span = (out->last_pix - out->first_pix + 1);
  out->distsum = distsum;
  out->distmean = ((float)distsum) / num_retro;
}

/// @brief Merge groups of retro clusters that are potentailly the same cluster
/// @param ins input clusters
/// @param count number of clusters
/// @param outs output clusters
/// @param limit_size max number of clusters to merge
/// @param dist_delta_max max distance delta between clusters to be merged
/// @param vsize_max max vertical size of merged clusters
/// @return number of clusters in the output array
/// @note It is assumed that the input clusters are sorted by pixel index, i.e. retro_central_idx 
int post_merge_groups(const RetroCluster *ins, int count, RetroCluster *outs,
                      int limit_size, float dist_delta_max, float vsize_max) {

  if (count < 1)
    return count;

  const RetroCluster *in;
  RetroCluster *out;
  int q = 0, p, n = 0;

  while (q < count) {
    in = &ins[q];
    out = &outs[n++];
    p = q;

    q++;

    while (q < count &&
           q - p < limit_size &&
           same_cluster_check(in, &ins[q], dist_delta_max, vsize_max))
    {
      q++;
    }

    // now that ins[p..q] are the same cluster, merge them into out
    merge_clusters(in, q - p, out);
  }

  return n;
}

void clustering_classify_size(const RetroCluster *clusters, int num_clusters,
                             u8 *types, Gen2ClusterInfo *pxclus, float cutoff, u16 size_thresh)
{
  const RetroCluster *c;
  ClusterInfo *clsinfo;

  float max_vsize = (float)size_thresh;

  for (int i = 0; i < num_clusters; i++)
  {
    c = &clusters[i];
    clsinfo = &pxclus->clus_info[i];
    clsinfo->pix_start = c->first_pix;
    clsinfo->pix_end = c->last_pix;
    clsinfo->is_small = 0;

    if (likely_small(c, cutoff) && estimte_cluster_vsize(c) < max_vsize)
    {
      // Set small retro flag for this cluster
      for (int p = c->first_pix; p <= c->last_pix; p++) {
        types[p] = (types[p] | SMALL_RETRO | WEAK_RETRO) & ~STRONG_RETRO;
      }

      clsinfo->is_small = 1;
    }
  }

  pxclus->clus_info_count = num_clusters;
}

#endif // __aarch64__
