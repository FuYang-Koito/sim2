#include <assert.h>
#include <math.h>
#include <string.h>

#include "retro_classification.h"
#include "spad_format.h"
#include "system_config.h"
#include "utils.h"

const static float TYPE1_MP_DST_LUT[] = {
  10.0f, 15.616f, 20.940f, 26.228f, 31.452f, 36.579, 41.686f, 46.856, 52.066f, 57.295, 62.520, 67.722, 72.987, 78.290, 83.713,
  89.123, 94.593, 100.08f, 105.66f, 111.28f, 116.96f, 122.66f, 128.51f, 134.43f, 140.52f, 146.68f, 153.07f, 159.76f, 166.91f, 175.21f, 400.0f, 400.0f
};

const static float TYPE2_MP_DST_LUT[] = {
  10.0f, 38.27f, 58.83f, 76.70f, 93.01f, 108.20f, 122.51f, 136.04f, 148.90f, 161.16f, 172.86f, 184.14f, 195.03f, 205.66f, 216.21f, 226.93f, 238.05f,
  250.0f, 400.0f, 400.0f, 400.0f, 400.0f, 400.0f, 400.0f, 400.0f, 400.0f, 400.0f, 400.0f, 400.0f, 400.0f, 400.0f, 400.0f, 400.0f,
};

const static float INT_CUT_MP_DST_LUT[] = {
  0.0f, 0.1f, 1.0f, 1.0f, 1.0f, 3.0f, 3.0f, 3.0f, 20.0f, 20.0f, 20.0f, 20.0f, 20.0f, 35.0f, 35.0f, 35.0f, 35.0f, 35.0f, 50.0f, 50.0f, 50.0f, 50.0f, 65.0f, 
  65.0f, 75.0f, 75.0f, 80.0f, 90.0f, 100.0f, 105.0f, 110.0f, 120.0f
};

int sanitize_mp_dst_table(float *mp_lut, const float *default_mp_lut, int lut_size) {
  bool bad_lut = false;

  for (int i = 0; i < lut_size && !bad_lut; i++) {
    if (isnan(mp_lut[i]) || isinf(mp_lut[i]) || (i > 0 && mp_lut[i] < mp_lut[i - 1])) {
      bad_lut = true;
    }
  }

  if (bad_lut) {
    for (int i = 0; i < lut_size; i++) {
      mp_lut[i] = default_mp_lut[i];
    }

    return -1;
  }

  return 0;
}

int sanitize_mp_dst_tables(void) {
  int e = 0;
  e += sanitize_mp_dst_table(sys_conf.mp_type1_distance_lut, TYPE1_MP_DST_LUT, 32);
  e += sanitize_mp_dst_table(sys_conf.mp_type2_distance_lut, TYPE2_MP_DST_LUT, 32);
  e += sanitize_mp_dst_table(sys_conf.mp_int_cut_distance_lut, INT_CUT_MP_DST_LUT, 32);
  return e != 0 ? -1 : 0;
}
