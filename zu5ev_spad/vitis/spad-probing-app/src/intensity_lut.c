
#include "intensity_lut.h"
#include <math.h>

u32 intenisty_a2q_table[A2Q_TABLE_SIZE];

void CalcIntensityLookupTable(u32 *table, int size, u16 max_signal, u32 max_value) {
  int i;
  double a, b, n, q;
  u32 e;

  n = max_signal;

  b = log(1.0 - 1 / n);

  for (i = 0; i < size && i < max_signal; i++) {
    a = log(1.0 - i / n);
    q = a / b;

    if (q > max_value)
      e = max_value;
    else
      e = (u32)lround(q);

    table[i] = e;
  }

  // fill remain elements to `max_value` if `max_signal < size`
  for (; i < size; i++) {
    table[i] = max_value;
  }
}