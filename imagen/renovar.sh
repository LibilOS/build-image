#!/bin/bash
# Pone al día una raíz ya construida con los paquetes de salida/, sin descargar nada. Más rápido que construir.sh cuando Debian no cambió.
# Uso: renovar.sh RAIZ-ANTERIOR [carpeta con .deb de Debian que falten]   Deja el resultado en $TRABAJO/raiz.
set -euo pipefail; cd "$(dirname "$0")"
# shellcheck source=../dispositivo.sh
source ../dispositivo.sh
V=$(cd "${1:?Indica la raíz anterior}" && pwd); X=${2:-}; T=${TRABAJO:?Indica TRABAJO}; R=$T/raiz; mkdir -p "$T"
[ "$V" != "$R" ] || { echo "TRABAJO no puede ser la misma carpeta"; exit 1; }
bash ../repo.sh; L=$LIBILOS_ROOT/salida/repo
for d in dev sys proc; do ! mountpoint -q "$R/$d" || { echo "ALTO: desmonta $R/$d"; exit 1; }; done
sudo rm -rf --one-file-system "$R"; sudo cp -a "$V" "$R"
sudo mkdir -p "$R/tmp/repo" "$R/tmp/mas"; [ -z "$X" ] || sudo cp "$X"/*.deb "$R/tmp/mas/"
(cd "$R/tmp/mas"; sudo sh -c 'apt-ftparchive packages . > Packages')
for d in proc sys dev; do sudo mount --bind /$d "$R/$d"; done; sudo mount --bind "$L" "$R/tmp/repo"
trap 'for d in tmp/repo dev sys proc; do sudo umount "$R/$d"; done' EXIT
sudo chroot "$R" /bin/bash -eu -s "${NUEVOS:-}" <<'F'
set -o pipefail; export LANG=C DEBIAN_FRONTEND=noninteractive
printf 'deb [trusted=yes] copy:/tmp/%s ./\n' repo mas > /tmp/repo.list
A="-o Dir::Etc::sourcelist=/tmp/repo.list -o Dir::Etc::sourceparts=- -o APT::Install-Recommends=false -o APT::Get::List-Cleanup=0"
apt-get $A update -qq
# Solo lo propio que ya estaba, más lo nuevo que se pida por su nombre.
P=$(dpkg-query -W -f '${Package} ${db:Status-Status}\n' 'libilos-*' | awk '$2=="installed"{print $1}')
apt-get $A install -y -q $P $1 2>&1 | grep -vE '^(Selecting|Preparing|Unpacking|Get:|\(Reading)' | tail -25
K=$(ls /usr/lib/modules); [ "$(echo $K | wc -w)" = 1 ]
depmod "$K"; rm -f /boot/initrd.img-*; update-initramfs -c -k "$K" 2>&1 | tail -3
[ -z "$(dpkg -C)" ]; apt-get clean; rm -rf /tmp/mas /tmp/repo.list /var/lib/apt/lists/*
rm -f /etc/ssh/ssh_host_* /var/lib/systemd/random-seed /var/lib/dbus/machine-id; : > /etc/machine-id; find /var/log -type f -delete
F
{ echo "fecha $(date +%F)"; echo "dispositivo $DEVICE"; echo "arquitectura $DEVICE_ARCH"; echo "kernel $(cat "$R"/usr/lib/modules/*/confirmacion)"; echo "desarrollo $(sudo test -e "$R/home/libil/.ssh/authorized_keys" && echo si || echo no)"; sudo chroot "$R" dpkg-query -W; } | sudo tee "$R/usr/share/libilos-imagen.txt" >/dev/null
sudo du -xsh "$R"; echo RAIZ-LISTA
