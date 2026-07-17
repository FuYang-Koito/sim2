#pragma once

#define ARRAY_SIZE(arr)    (sizeof(arr) / sizeof((arr)[0]))
#define FIELD_SIZE(t, f)   (sizeof(((t *)0)->f))

#define RANGE_OVERLAPPED(s0, e0, s1, e1)  (!((e1) <= (s0) || (s1) >= (e0)))

#define container_of(ptr, type, member)                \
  ({                                                   \
    const typeof(((type *)0)->member) *__mptr = (ptr); \
    (type *)((char *)__mptr - offsetof(type, member)); \
  })

#define MAX(a, b)      ((a) > (b) ? (a) : (b))
#define MIN(a, b)      ((a) < (b) ? (a) : (b))

#define align_down(x, a) ((x) & ~((typeof(x))(a)-1))
#define align_up(x, a)   align_down((x) + (a)-1, a)

#define BIT(pos)                (1 << (pos))
#define BIT_FIELD(data, offset) ((data) << (offset))

#define ALL_ONES(wid)         (~(-1U << (wid)))
#define BIT_MASK(offset, wid) (ALL_ONES(wid) << (offset))
#define SET_BIT(x, pos)       ((x) | BIT(pos))
#define CLEAR_BIT(x, pos)     ((x) & (~BIT(pos)))
#define SET_MASK(x, mask)     ((x) | (mask))
#define CLEAR_MASK(x, mask)   ((x) & (~(mask)))
#define CHECK_BIT(x, pos)     (((x)&BIT(pos)) != 0)

#define CLEAR_BIT_FIELD(data, roffset, wid) ((data) & (~BIT_MASK(roffset, wid)))
#define SET_BIT_FIELD(data, field, roffset) ((data) | ((field) << (roffset)))
