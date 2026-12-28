#!/bin/bash
# En la máquina virtual: paquete libilos-kernel con el kernel ya compilado, sus módulos y la descripción del equipo.
# Uso: KERNEL_OUT=carpeta empaquetar.sh REVISION
set -euo pipefail
N=${1:?Indica la revisión, por ejemplo 2}; F=${KERNEL_SRC:-$HOME/k73/linux}; O=${KERNEL_OUT:-$HOME/k73/out}; S=$(cd "$(dirname "$0")/../../.." && pwd)/salida
[ -z "$(git -C "$F" status --porcelain)" ] || { echo "La fuente tiene cambios sin guardar"; exit 1; }
K=$(cat "$O/include/config/kernel.release"); C=$(git -C "$F" rev-parse HEAD); P=$(mktemp -d); trap 'rm -rf "$P"' EXIT; chmod 755 "$P"
make -s -C "$F" O="$O" ARCH=arm64 LLVM=1 INSTALL_MOD_PATH="$P/usr" INSTALL_MOD_STRIP=1 modules_install
M=$P/usr/lib/modules/$K; rm -f "$M/build" "$M/source"
install -m644 "$O/arch/arm64/boot/vmlinuz.efi" "$M/vmlinuz"; install -m644 "$O/arch/arm64/boot/dts/qcom/sm7125-xiaomi-joyeuse-huaxing.dtb" "$M/joyeuse.dtb"
install -D -m644 "$O/.config" "$P/boot/config-$K"; echo "$C" > "$M/confirmacion"
mkdir "$P/DEBIAN"
printf 'Package: libilos-kernel\nVersion: %s-%s\nArchitecture: arm64\nMaintainer: LibilOS <libilos@localhost>\nSection: kernel\nPriority: optional\nDepends: kmod\nDescription: Linux %s para el Redmi Note 9 Pro\n Confirmación %s.\n' "${K%-libilos}" "$N" "$K" "$C" > "$P/DEBIAN/control"
printf '#!/bin/sh\nset -e\ndepmod -a %s\n' "$K" > "$P/DEBIAN/postinst"; chmod 755 "$P/DEBIAN/postinst"
dpkg-deb --root-owner-group -Zzstd -b "$P" "$S/libilos-kernel_${K%-libilos}-${N}_arm64.deb"
