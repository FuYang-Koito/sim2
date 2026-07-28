#!/usr/bin/env bash
# Build the standalone gain/plan-parameter sweep simulation runner.
#
# It links the REAL firmware controller (loop.c / motion_compute.c / plan.c).
# plan.c is parameterised: every tunable input defaults to its production value,
# and gain_sim overrides selected values for one run by force-including
# build/sim_params.h when recompiling plan.c.  Nothing else depends on the
# parameters, so only plan.o is rebuilt per run (see --plan-only).
#
# The firmware targets GCC 15 / C23; this machine has gcc-11, so three C23
# features are bridged with compiler flags only (no firmware source edits):
#   -include stdbool.h   : C23 built-in bool/true/false
#   -Dauto=__auto_type   : C23 auto -> the GNU __auto_type extension
# and a build-dir copy of loop.c has its "libc too old" fallback switched off so
# it uses glibc's fminimum_magf (numerically identical).  Repo sources are left
# untouched.
#
# Usage:
#   build.sh              full build (params-independent objects + plan + link)
#   build.sh --plan-only  recompile plan.o with build/sim_params.h and relink
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/.." && pwd)"          # zu5ev_spad/
FW="$REPO/vitis/real-time/src"
MC="$FW/motion_compute"
SPAD="$REPO/vitis/spad-app/src"
BUILD="$HERE/build"
mkdir -p "$BUILD/compat"

CC=gcc-11
CXX=g++-11

INC="-I$BUILD -I$BUILD/compat -I$FW -I$MC -I$SPAD/include"
CFLAGS="-std=gnu2x -O2 -ffp-contract=off -include stdbool.h -Dauto=__auto_type $INC"
CXXFLAGS="-std=c++20 -O2 -ffp-contract=off $INC"

# An empty overrides header means "all defaults" (production values).
[ -f "$BUILD/sim_params.h" ] || : > "$BUILD/sim_params.h"

compile_plan() {
  # plan.c is the only object that depends on sim_params.h.
  $CC $CFLAGS -include "$BUILD/sim_params.h" -c "$MC/plan.c" -o "$BUILD/plan.o"
}
link() {
  $CXX "$BUILD/sim_runner.o" "$BUILD/loop.o" "$BUILD/motion_compute.o" \
       "$BUILD/plan.o" -lm -o "$BUILD/sim_runner"
}

if [ "${1:-}" = "--plan-only" ]; then
  compile_plan
  link
  exit 0
fi

# xparameters mock, minus the C23 digit separators gcc-11 can't parse.
sed "s/'//g" "$REPO/test/mock_headers/xparameters.h" > "$BUILD/compat/xparameters.h"
# loop.c copy that uses glibc's fminimum_magf instead of the too-old-libc fallback.
sed 's/__STDC_VERSION__ < 202311L/0/' "$MC/loop.c" > "$BUILD/loop_sim.c"

echo "[1/4] compiling firmware (params-independent)"
$CC  $CFLAGS -c "$BUILD/loop_sim.c"    -o "$BUILD/loop.o"
$CC  $CFLAGS -c "$MC/motion_compute.c" -o "$BUILD/motion_compute.o"
echo "[2/4] compiling sim_runner (C++)"
$CXX $CXXFLAGS -c "$HERE/sim_runner.cpp" -o "$BUILD/sim_runner.o"
echo "[3/4] compiling plan (parameterised)"
compile_plan
echo "[4/4] linking"
link
echo "OK -> $BUILD/sim_runner"
