#!/bin/bash
# Carga el perfil del dispositivo indicado en DEVICE (por defecto: xiaomi/miatoll).
# Uso: source "$(dirname "$0")/dispositivo.sh" (o ../dispositivo.sh)

LIBILOS_ROOT=${LIBILOS_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)}
DEVICE=${DEVICE:-xiaomi/miatoll}
DEVICE_DIR="$LIBILOS_ROOT/device/$DEVICE"
DEVICE_CONF="$DEVICE_DIR/device.conf"

if [ ! -f "$DEVICE_CONF" ]; then
	echo "ERROR: No se encontró el perfil del dispositivo: $DEVICE_CONF" >&2
	echo "Dispositivos disponibles:" >&2
	find "$LIBILOS_ROOT/device" -maxdepth 3 -name device.conf 2>/dev/null | sed "s|$LIBILOS_ROOT/device/||; s|/device.conf||" >&2
	exit 1
fi

# Valores por defecto que cada device.conf puede sobrescribir
DEVICE_ARCH="arm64"
DEVICE_SUITE="trixie"
DEVICE_PACKAGES=""
DEVICE_REQUIRES_FIRMWARE="0"
DEVICE_REQUIRES_QCOM_SENSORS="0"
DEVICE_KERNEL_LOCALVERSION="-libilos"
DEVICE_KERNEL_LLVM="1"
DEVICE_KERNEL_IMAGE="vmlinuz.efi"
DEVICE_KERNEL_TARGETS="Image vmlinuz.efi modules"
DEVICE_KERNEL_PACKAGE="libilos-kernel"
DEVICE_KERNEL_PROVIDES=""
DEVICE_KERNEL_REPLACES=""
DEVICE_KERNEL_CONFIG_FLAGS=()
DEVICE_BOOT_TYPE="systemd-boot-fastboot"
DEVICE_BOOT_DIR="libilos"
DEVICE_BOOT_CMDLINE="boot=libilos console=tty0 loglevel=6 panic=20"
DEVICE_FASTBOOT_BLOCK_SIZE="4096"

# shellcheck disable=SC1090
source "$DEVICE_CONF"

export LIBILOS_ROOT DEVICE DEVICE_DIR DEVICE_NAME DEVICE_VENDOR DEVICE_MODEL DEVICE_VARIANT DEVICE_ARCH DEVICE_SUITE
