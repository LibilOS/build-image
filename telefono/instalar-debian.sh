#!/bin/sh
# Añade LibilOS sobre Debian como segundo arranque. No borra ni sustituye el sistema actual.
# Deshacer: desinstalar-debian.sh
set -eu
cd "$(dirname "$0")"
[ "$(id -u)" = 0 ] || { echo "Ejecútalo con sudo"; exit 1; }
grep -aq 'Global, Huaxing' /proc/device-tree/model || { echo "Modelo distinto: no instalo"; exit 1; }
E=/boot/loader/entries; [ -f $E/pmos.conf ] && mountpoint -q /boot || { echo "No encuentro el arranque"; exit 1; }
sha256sum -c SHA256SUMS >/dev/null || { echo "Archivos dañados: no instalo"; exit 1; }
[ ! -e /libilos/debian ] || { echo "Ya existe /libilos/debian: usa antes desinstalar-debian.sh"; exit 1; }
[ "$(df -Pk / | awk 'NR==2{print $4}')" -gt 6000000 ] || { echo "Falta espacio en el teléfono"; exit 1; }
[ "$(df -Pk /boot | awk 'NR==2{print $4}')" -gt $(( $(du -k vmlinuz initrd | awk '{s+=$1} END{print s}') + 4096 )) ] || { echo "Falta espacio en /boot"; exit 1; }
D=$(blkid -s UUID -o value "$(awk '$2=="/"{d=$1} END{print d}' /proc/mounts)" 2>/dev/null || true)
[ -n "$D" ] || D=$(awk '$2=="/" && $1 ~ /^UUID=/ {sub("UUID=","",$1); print $1}' /etc/fstab)
[ -e "/dev/disk/by-uuid/$D" ] || { echo "No identifico la partición de datos"; exit 1; }
[ -n "$D" ] || { echo "No identifico la partición"; exit 1; }
echo "Copiando Debian; tarda un par de minutos..."
mkdir -p /libilos/nuevo; gzip -dc raiz.tar.gz | tar -xpf - -C /libilos/nuevo --numeric-owner
# Tu misma clave de este sistema, sin mostrarla
H=$(awk -F: '$1=="libil"{print $2}' /etc/shadow)
awk -F: -v OFS=: -v h="$H" '$1=="libil"{$2=h}1' /libilos/nuevo/etc/shadow > /libilos/nuevo/etc/shadow.n
cat /libilos/nuevo/etc/shadow.n > /libilos/nuevo/etc/shadow; rm /libilos/nuevo/etc/shadow.n
mv /libilos/nuevo /libilos/debian
mkdir -p /boot/libilos73; cp vmlinuz initrd joyeuse.dtb /boot/libilos73/; sync
for f in vmlinuz initrd joyeuse.dtb; do cmp $f /boot/libilos73/$f; done
[ -f /libilos/loader.conf.antes ] || { [ -f /boot/loader/loader.conf ] && cp /boot/loader/loader.conf /libilos/loader.conf.antes || : > /libilos/loader.conf.antes; }
cat > $E/libilos.conf <<F
title LibilOS (Debian 13, Linux 7.3)
sort-key zz-libilos
linux /libilos73/vmlinuz
initrd /libilos73/initrd
devicetree /libilos73/joyeuse.dtb
options boot=libilos libilos.disco=UUID=$D libilos.raiz=/libilos/debian console=tty0 loglevel=6 panic=20
F
printf 'timeout 10\ndefault pmos.conf\n' > /boot/loader/loader.conf; sync
cat $E/libilos.conf; echo "INSTALADO. El sistema actual sigue siendo el predeterminado."
