#!/bin/bash
set -euo pipefail
# shellcheck source=../dispositivo.sh
source "$(dirname "$0")/../dispositivo.sh"
F=${KERNEL_SRC:-$HOME/k73/linux}; O=${KERNEL_OUT:-$HOME/k73/out}; mkdir -p "$O"
CFG="$DEVICE_DIR/$DEVICE_KERNEL_CONFIG"
[ -f "$CFG" ] || CFG="$(dirname "$0")/$(basename "$DEVICE_KERNEL_CONFIG")"
export ARCH="$DEVICE_ARCH" LLVM="$DEVICE_KERNEL_LLVM"
cd "$F"
cp "$CFG" "$O/.config"
./scripts/config --file "$O/.config" --set-str LOCALVERSION "$DEVICE_KERNEL_LOCALVERSION" "${DEVICE_KERNEL_CONFIG_FLAGS[@]}"
./scripts/config --keep-case --file "$O/.config" -e FONTS -e FONT_8x8 -e FONT_8x16 -e FONT_TER16x32
# Subsistema Android (Droidloom): binderfs (driver C clásico), EROFS y SquashFS ZSTD.
./scripts/config --file "$O/.config" \
	-e ANDROID_BINDER_IPC -e ANDROID_BINDERFS -d ANDROID_BINDER_IPC_RUST \
	-e EROFS_FS -e EROFS_FS_XATTR -e EROFS_FS_POSIX_ACL -e EROFS_FS_SECURITY \
	-e EROFS_FS_BACKED_BY_FILE -e EROFS_FS_ZIP -e EROFS_FS_ZIP_LZMA -e EROFS_FS_ZIP_DEFLATE -e EROFS_FS_ZIP_ZSTD \
	-e SQUASHFS_ZSTD
# Pantalla, táctil y teclado del emulador (imagen/emular.sh): módulos que en el teléfono no se cargan.
./scripts/config --file "$O/.config" -m DRM_VIRTIO_GPU -e DRM_VIRTIO_GPU_KMS -m VIRTIO_INPUT
make -s O="$O" olddefconfig 2>&1 | tail -5
grep -c =m "$O/.config"
if [ -n "${DEVICE_KERNEL_DTB:-}" ]; then
	make -s O="$O" "$DEVICE_KERNEL_DTB" 2>&1 | tail -15
	ls -l "$O/arch/$DEVICE_ARCH/boot/dts/$DEVICE_KERNEL_DTB"
fi
