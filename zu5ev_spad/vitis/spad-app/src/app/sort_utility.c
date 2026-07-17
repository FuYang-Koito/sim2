
#include "sort_utility.h"

int SortedArrayInsert(SortedArray *sa, u32 elt) {
  u32 *elts = sa->data;
  s32 n;

  if (!elts || (sa->capacity < 1))
    return -1;

  if (sa->nelts == 0) {
    elts[0] = elt;
  } else {
    // find the insert position
    for (n = sa->nelts; n > 0 && elt > elts[n - 1]; n--) {
      elts[n] = elts[n - 1];
    }

    elts[n] = elt;
  }

  sa->nelts++;

  if (sa->nelts > sa->capacity) {
    sa->nelts = sa->capacity;
    return 1;
  }

  return 0;
}