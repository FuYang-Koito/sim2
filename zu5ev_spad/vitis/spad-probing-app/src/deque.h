
#pragma once

#include <stdbool.h>
#include <assert.h>
#include "xil_types.h"

typedef struct Deque_s {
  u32 *elts;
  u32 nelts;
  u32 head;
  u32 tail;
  u32 capacity;
} Deque;

/// @brief Initialize a given Deque object
/// @param q pointer to a Deque object
static inline void DequeNew(Deque *q, u32 *elts, int capacity) {
  assert(q != NULL && elts != NULL && capacity > 0);
  q->elts = elts;
  q->head = 0;
  q->tail = 0;
  q->nelts = 0;
  q->capacity = capacity;
}

/// @brief Pop one element from the front of a deque and return the element
/// @param q pointer to a Deque object
/// @return popped element
static inline u32 DequePopLeft(Deque *q) {
  assert(q != NULL && q->nelts > 0);
  u32 e = q->elts[q->head];
  q->head = (q->head + 1) % q->capacity;
  q->nelts--;
  return e;
}

/// @brief Pop one element from the back of a deque and return the element
/// @param q pointer to a Deque object
/// @return popped element
static inline u32 DequePop(Deque *q) {
  assert(q != NULL && q->nelts > 0);
  q->tail = (q->tail - 1) % q->capacity;
  u32 e = q->elts[q->tail];
  q->nelts--;
  return e;
}

/// @brief Push a new element into the deque
/// @param q pointer to a Deque object
/// @param e element to push into the deque
static inline void DequePush(Deque *q, u32 e) {
  assert(q != NULL && q->nelts < q->capacity);
  q->elts[q->tail] = e;
  q->tail = (q->tail + 1) % q->capacity;
  q->nelts++;
}