#!/bin/bash
set -uo pipefail
# shellcheck source=../dispositivo.sh
source "$(dirname "$0")/../dispositivo.sh"
F=${KERNEL_SRC:-$HOME/k73/linux}; O=${KERNEL_OUT:-$HOME/k73/out}; JOBS=${JOBS:-$(nproc 2>/dev/null || echo 4)}
export ARCH="$DEVICE_ARCH" LLVM="$DEVICE_KERNEL_LLVM" KBUILD_BUILD_USER=libilos KBUILD_BUILD_HOST=libilos
cd "$F"
# shellcheck disable=SC2086
nice make LOCALVERSION= -k -j"$JOBS" O="$O" $DEVICE_KERNEL_TARGETS ${DEVICE_KERNEL_DTB:-} > "$O.log" 2>&1; r=$?
echo "salida $r" | tee -a "$O.log"; date
grep -nE "error:|Error [0-9]" "$O.log" | head -20
exit $r
