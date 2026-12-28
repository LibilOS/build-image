#!/bin/bash
# Empaqueta el kernel compilado, sus módulos y el DTB para el dispositivo activo (DEVICE=vendor/model).
# Uso: DEVICE=xiaomi/miatoll KERNEL_OUT=carpeta empaquetar.sh REVISION
set -euo pipefail
# shellcheck source=../dispositivo.sh
source "$(dirname "$0")/../dispositivo.sh"
N=${1:?Indica la revisión, por ejemplo 2}; F=${KERNEL_SRC:-$HOME/k73/linux}; O=${KERNEL_OUT:-$HOME/k73/out}; S="$LIBILOS_ROOT/salida"
mkdir -p "$S"
[ -z "$(git -C "$F" status --porcelain)" ] || { echo "La fuente tiene cambios sin guardar"; exit 1; }
K=$(cat "$O/include/config/kernel.release"); C=$(git -C "$F" rev-parse HEAD); P=$(mktemp -d); trap 'rm -rf "$P"' EXIT; chmod 755 "$P"
make -s -C "$F" O="$O" ARCH="$DEVICE_ARCH" LLVM="$DEVICE_KERNEL_LLVM" INSTALL_MOD_PATH="$P/usr" INSTALL_MOD_STRIP=1 modules_install
M="$P/usr/lib/modules/$K"; rm -f "$M/build" "$M/source"
install -m644 "$O/arch/$DEVICE_ARCH/boot/$DEVICE_KERNEL_IMAGE" "$M/vmlinuz"
if [ -n "${DEVICE_KERNEL_DTB:-}" ]; then
	install -m644 "$O/arch/$DEVICE_ARCH/boot/dts/$DEVICE_KERNEL_DTB" "$M/${DEVICE_DTB_NAME:-$(basename "$DEVICE_KERNEL_DTB")}"
fi
install -D -m644 "$O/.config" "$P/boot/config-$K"; echo "$C" > "$M/confirmacion"
mkdir "$P/DEBIAN"
PKG=${DEVICE_KERNEL_PACKAGE:-libilos-kernel}
V="${K%"$DEVICE_KERNEL_LOCALVERSION"}-$N"
MAINT=${LIBILOS_MAINTAINER:-LibilOS <dev@libilos.org>}
{
	printf 'Package: %s\nVersion: %s\nArchitecture: %s\nMaintainer: %s\nSection: kernel\nPriority: optional\nDepends: kmod\n' "$PKG" "$V" "$DEVICE_ARCH" "$MAINT"
	[ -z "${DEVICE_KERNEL_PROVIDES:-}" ] || printf 'Provides: %s\n' "$DEVICE_KERNEL_PROVIDES"
	[ -z "${DEVICE_KERNEL_REPLACES:-}" ] || printf 'Replaces: %s (<< %s)\nBreaks: %s (<< %s)\n' "$DEVICE_KERNEL_REPLACES" "$V" "$DEVICE_KERNEL_REPLACES" "$V"
	printf 'Description: Linux %s para %s\n Confirmación %s.\n' "$K" "$DEVICE_NAME" "$C"
} > "$P/DEBIAN/control"
printf '#!/bin/sh\nset -e\ndepmod -a %s\n' "$K" > "$P/DEBIAN/postinst"; chmod 755 "$P/DEBIAN/postinst"
dpkg-deb --root-owner-group -Zzstd -b "$P" "$S/${PKG}_${V}_${DEVICE_ARCH}.deb"
# Paquete vacío con el nombre anterior: "apt upgrade" lo sube de versión y así instala el nuevo.
if [ -n "${DEVICE_KERNEL_REPLACES:-}" ]; then
	rm -rf "$P"; mkdir -p "$P/DEBIAN"; chmod 755 "$P"
	printf 'Package: %s\nVersion: %s\nArchitecture: %s\nMaintainer: %s\nSection: oldlibs\nPriority: optional\nDepends: %s (>= %s)\nDescription: Paquete de paso a %s\n Se puede quitar cuando el nuevo esté instalado.\n' \
		"$DEVICE_KERNEL_REPLACES" "$V" "$DEVICE_ARCH" "$MAINT" "$PKG" "$V" "$PKG" > "$P/DEBIAN/control"
	dpkg-deb --root-owner-group -Zzstd -b "$P" "$S/${DEVICE_KERNEL_REPLACES}_${V}_${DEVICE_ARCH}.deb"
fi
