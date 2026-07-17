
/*******************************************************************
 **                                                               **
 **  Copyright(C) 2024 Cepton Technologies. All Rights Reserved.  **
 **  Contact: https://www.cepton.com                              **
 **                                                               **
 *******************************************************************/

// DO NOT EDIT. This file is generated automatically by cmake.

#ifndef SPAD_VERSION_H_IN_POEVR4TU
#define SPAD_VERSION_H_IN_POEVR4TU

#define VERSION_NUMBER_LE(major, minor, build, revision)    \
  ((revision << 24) | (build << 16) | (minor << 8) | (major))

#define SPAD_VERSION_MAJOR    (2)
#define SPAD_VERSION_MINOR    (0)
#define SPAD_VERSION_BUILD    (0)
#define SPAD_VERSION_REVISION (255)

#define SPAD_VERSION_NUMBER                                 \
  VERSION_NUMBER_LE(SPAD_VERSION_MAJOR, SPAD_VERSION_MINOR, \
                    SPAD_VERSION_BUILD, SPAD_VERSION_REVISION)


#endif /* end of include guard: APM_SW_VERSION_H_IN_POEVR4TU */

