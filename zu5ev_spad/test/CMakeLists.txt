cmake_minimum_required(VERSION 3.24)
project(test)
# The linter requires it.
set(CMAKE_EXPORT_COMPILE_COMMANDS On)

# When this part was first added, the developer had CMake verison 3.31, GCC 15,
# and clang-tidy 21.  The -std flag needed to be in the compile commands file
# for clang-tidy to recognize the bool type in C.  CMake only supported setting
# the CMAKE_C_STANDARD option to 23.  It had no effect on the options written in
# the compile commands file because GCC did not require it.  So the option was
# added this way.
add_compile_options($<$<COMPILE_LANGUAGE:C>:-std=gnu2y>)
set(CMAKE_CXX_STANDARD 23)

include(FetchContent)
FetchContent_Declare(
  googletest
  URL https://github.com/google/googletest/archive/52eb8108c5bdec04579160ae17225d66034bd723.zip
  DOWNLOAD_EXTRACT_TIMESTAMP false
)
FetchContent_MakeAvailable(googletest)
enable_testing()
include(GoogleTest)

# These variables are set following the Google Test stuff.  Only our own files
# get linted.
set(CMAKE_C_CLANG_TIDY clang-tidy)
set(CMAKE_CXX_CLANG_TIDY clang-tidy)

foreach(name fnv_hash number_utilities random time_arithmetic)
  add_library("${name}" "../vitis/spad-app/src/${name}.c")
  add_executable("test_${name}" "test_${name}.cpp")
  target_link_libraries("test_${name}" GTest::gtest_main "${name}")
  gtest_discover_tests("test_${name}")
endforeach()
add_library(motion_compute
  ../vitis/real-time/src/motion_compute/loop.c
  ../vitis/real-time/src/motion_compute/motion_compute.c
  ../vitis/real-time/src/motion_compute/plan.c)
add_executable(test_motion_compute test_motion_compute.cpp)
target_link_libraries(test_motion_compute
  GTest::gtest_main
  motion_compute
  number_utilities)
gtest_discover_tests(test_motion_compute)
add_library(ptp
  ../vitis/spad-app/src/ptp/ptp_link_delay.c
  ../vitis/spad-app/src/ptp/ptp_pll.c
  ../vitis/spad-app/src/ptp/ptp_slave.c)
add_executable(test_ptp test_ptp.cpp)
target_link_libraries(test_ptp GTest::gtest_main ptp)
gtest_discover_tests(test_ptp)

include_directories(../vitis/real-time/src)
include_directories(../vitis/spad-app/src/include)
include_directories(mock_headers)
target_link_libraries(ptp random time_arithmetic number_utilities)
target_link_libraries(random fnv_hash)
target_link_libraries(time_arithmetic number_utilities)
