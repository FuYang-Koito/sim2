#pragma once

#ifdef __aarch64__

#include "inter_processor.h"
#include "xil_types.h"

#define MPI         3.14159265358979323846
#define DEG2RAD(x)  ((x) * (MPI / 180.0))

#define WEAK_RETRO        0x01
#define STRONG_RETRO      0x02
#define ALL_RETRO         (WEAK_RETRO | STRONG_RETRO)
#define ADAPTIVE_POWER    0x04
#define SMALL_RETRO       0x08

struct RetroCluster_s {
  u16 first_pix;
  u16 last_pix;
  u16 num_retro;
  u16 retro_central_idx;
  u32 span;
  u32 distsum;
  float distmean;
};

typedef struct RetroCluster_s RetroCluster;

void clustering_init(void);

int clustering_findall(RetroCluster *outs, int max_clusters,
                       const u16 *pixdists, const u8 *types, int pixel_count,
                       u16 max_skip, float ddelta_max, float vsize_max);

void clustering_classify_size(const RetroCluster *clusters, int num_clusters,
                              u8 *types, Gen2ClusterInfo *pxclus, float cutoff, u16 size_thresh);

#endif