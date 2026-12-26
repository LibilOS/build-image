#!/bin/sh
# Actualiza LibilOS sobre Debian desde el sistema de siempre. No toca ese sistema.
# Guarda el kernel anterior en /boot/libilos73/anterior.
set -eu
cd "$(dirname "$0")"
[ "$(id -u)" = 0 ] || { echo "Ejecútalo con sudo"; exit 1; }
R=/libilos/debian; B=/boot/libilos73; K=7.3.11-libilos; Q=/usr/share/qcom
[ -d $R/usr/lib/modules ] || { echo "LibilOS sobre Debian no está instalado aquí"; exit 1; }
[ ! -e $R/proc/1 ] || { echo "Debian está en uso: hazlo desde el sistema de siempre"; exit 1; }
mountpoint -q /boot && [ -f $B/vmlinuz ] || { echo "No encuentro el arranque"; exit 1; }
[ -d $Q/sm7125/Xiaomi/miatoll ] || { echo "Faltan los datos de sensores"; exit 1; }
sha256sum -c SHA256SUMS >/dev/null || { echo "Archivos dañados: no actualizo"; exit 1; }
[ "$(df -Pk /boot | awk 'NR==2{print $4}')" -gt $(( $(du -k vmlinuz initrd | awk '{s+=$1} END{print s}') * 2 + 4096 )) ] || { echo "Falta espacio en /boot"; exit 1; }
rm -rf $R/usr/lib/modules/$K.nuevo; mkdir $R/usr/lib/modules/$K.nuevo
gzip -dc modulos.tar.gz | tar -xpf - -C $R/usr/lib/modules/$K.nuevo --numeric-owner
gzip -dc archivos.tar.gz | tar -xpf - -C $R --numeric-owner
mkdir -p $R/usr/share/qcom; cp -a $Q/. $R/usr/share/qcom/
# Conserva el último juego instalado; repetir la actualización no lo pisa
if ! cmp -s vmlinuz $B/vmlinuz || ! cmp -s joyeuse.dtb $B/joyeuse.dtb; then mkdir -p $B/anterior; cp $B/vmlinuz $B/initrd $B/joyeuse.dtb $B/anterior/; fi
rm -rf $R/usr/lib/modules/$K; mv $R/usr/lib/modules/$K.nuevo $R/usr/lib/modules/$K
cp vmlinuz initrd joyeuse.dtb $B/; sync
for f in vmlinuz initrd joyeuse.dtb; do cmp $f $B/$f; done
echo "ACTUALIZADO. El sistema de siempre sigue siendo el predeterminado."
