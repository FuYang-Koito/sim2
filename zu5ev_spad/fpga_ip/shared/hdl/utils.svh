`ifndef __UTILS_SHV__
`define __UTILS_SHV__

`define ABS(x) ((x) >= 0 ? (x) : -(x))
`define MAX(x, y) ((x) > (y) ? (x) : (y))
`define MIN(x, y) ((x) < (y) ? (x) : (y))
`define LIMIT(x, min, max) (`MIN(`MAX((x), (min)), (max)))

`endif
