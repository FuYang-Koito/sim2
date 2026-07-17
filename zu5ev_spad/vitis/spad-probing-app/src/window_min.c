

#include "window_min.h"

typedef union {
  struct {
    u16 value;
    u16 index;
  };
  u32 u;
} IndexedValue;


u16 WindowedMinAdd(Deque *q, u16 i, u16 e, u16 w) {
  IndexedValue iv;

  while (q->nelts > 0) {
    iv.u = q->elts[(q->tail - 1) % q->capacity];

    if (iv.value < e)
      break;

    DequePop(q);
  }

  iv.index = i;
  iv.value = e;

  DequePush(q, iv.u);

  while (q->nelts > 0) {
    iv.u = q->elts[q->head];

    if (i - iv.index < w)
      break;

    DequePopLeft(q);
  }

  return (q->elts[q->head] & 0xFFFF);
}