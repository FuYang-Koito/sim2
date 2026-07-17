#pragma once

#define MIN(a, b)  ((a) > (b) ? (b) : (a))
#define MAX(a, b)  ((a) < (b) ? (b) : (a))

#define ARRAY_SIZE(arr)    (sizeof(arr) / sizeof((arr)[0]))