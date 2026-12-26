#!/bin/sh
# Dentro de Debian: añade al menú una opción para probar la carga. No cambia las opciones existentes.
set -eu; cd "$(dirname "$0")"
[ "$(id -u)" = 0 ] || { echo "Ejecútalo con sudo"; exit 1; }
sha256sum -c --quiet SHA256SUMS || { echo "Archivos dañados: no sigo"; exit 1; }
M=$(mktemp -d); mount "${DISCO:-/dev/disk/by-uuid/1E17-BB2F}" "$M"; trap 'umount "$M"; rmdir "$M"' EXIT
E=$M/loader/entries; [ -f $E/libilos.conf ] && [ -f $E/pmos.conf ] && [ -s $M/libilos73/vmlinuz ] || { echo "No encuentro el arranque"; exit 1; }
mkdir -p $M/libilos73/carga; cp joyeuse.dtb $M/libilos73/carga/; cmp joyeuse.dtb $M/libilos73/carga/joyeuse.dtb
sed -e 's|^title .*|title LibilOS (prueba de carga)|' -e 's|^sort-key .*|sort-key zz-libilos-carga|' -e 's|^devicetree .*|devicetree /libilos73/carga/joyeuse.dtb|' $E/libilos.conf > libilos-carga.conf
grep -q '^devicetree /libilos73/carga/' libilos-carga.conf && grep -q '^linux /libilos73/vmlinuz' libilos-carga.conf || { echo "No pude crear la opción"; exit 1; }
cp libilos-carga.conf $E/; sync; ls $E; grep default $M/loader/loader.conf
echo "LISTO. Elige: LibilOS (prueba de carga)"
