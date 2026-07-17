#pragma once

#include <stdint.h>

#define MAKE_U32V(major, minor, build, revision)    \
  (((uint32_t)revision << 24U) | ((uint32_t)build << 16U) | \
   ((uint32_t)minor << 8U) | (major))

#define SSBL_VERSION_MAJOR    (1)
#define SSBL_VERSION_MINOR    (0)
#define SSBL_VERSION_BUILD    (0)
#define SSBL_VERSION_REVISION (0)

#define SSBL_VERSION_NUMBER                                 \
  MAKE_U32V(SSBL_VERSION_MAJOR, SSBL_VERSION_MINOR, \
                    SSBL_VERSION_BUILD, SSBL_VERSION_REVISION)
