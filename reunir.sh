#!/bin/bash
# En la máquina virtual: reúne paquetes de salida/ en una carpeta instalable sin Internet y la prueba.
# Uso: reunir.sh NOMBRE paquete.deb...    Las dependencias extra se pasan como un .deb más.
set -euo pipefail
B=$(cd "$(dirname "$0")" && pwd); D=$B/../../salida/$1; shift; rm -rf "$D"; mkdir -p "$D/paquetes"
cp "$@" "$D/paquetes/"; cp "$B/telefono/instalar.sh" "$D/"; (cd "$D"; sha256sum instalar.sh paquetes/* > SHA256SUMS)
L=~/limpia/raiz; mountpoint -q $L || { echo "Falta la raíz de pruebas"; exit 1; }
sudo rm -rf $L/tmp/i; sudo cp -r "$D" $L/tmp/i; sudo unshare -n chroot $L sh /tmp/i/instalar.sh
sudo chroot $L sh -c 'dpkg-query -W "libilos-*"; dpkg -C'; sudo rm -rf $L/tmp/i
