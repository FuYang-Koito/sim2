
#pragma once

#include "deque.h"

/// @brief Process new input index/value pair for sliding window min
/// @param q pointer to used Deque object
/// @param i index of new value
/// @param e new value
/// @param w window size
/// @return current min value in window
u16 WindowedMinAdd(Deque *q, u16 i, u16 e, u16 w);