#ifndef _SORTED_ARRARY_INCLUDED_
#define _SORTED_ARRARY_INCLUDED_

#include "xil_types.h"

typedef struct SortedArray_s {
  u32 *data;
  s32 nelts;
  s32 capacity;
} SortedArray;

typedef struct MinMax_s {
  u32 min;
  u32 max;
} MinMax;

static inline void SortedArrayNew(SortedArray *sa, u32 *elts, s32 capacity) {
  sa->data = elts;
  sa->nelts = 0;
  sa->capacity = capacity;
}

int SortedArrayInsert(SortedArray *sa, u32 elt);

static inline void MinMaxNew(MinMax *mm) {
  mm->max = 0u;
  mm->min = 0xFFFFFFFFu;
}

static inline void MinMaxAdd(MinMax *mm, u32 newval) {
  if (mm->max < newval)
    mm->max = newval;

  if (mm->min > newval)
    mm->min = newval;
}

#endif