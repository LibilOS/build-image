#!/bin/bash
# En la máquina virtual: crea la raíz completa de LibilOS desde cero, con los paquetes de salida/.
# Uso: FIRMWARE=carpeta SENSORES=carpeta LLAVE_PUB=archivo construir.sh
# FIRMWARE y SENSORES se extraen del propio teléfono y no se publican. Con LLAVE_PUB, la imagen es de desarrollo: SSH por USB con esa llave.
set -euo pipefail; cd "$(dirname "$0")"
: "${FIRMWARE:?Falta la carpeta de firmware}" "${SENSORES:?Falta la carpeta de datos de sensores}"
T=${TRABAJO:-$HOME/imagen}; R=$T/raiz; mkdir -p "$T/tmp"
bash ../repo.sh; REPO=$(cd ../../../salida/repo && pwd)
PROPIOS=$(cd "$REPO"; for f in *.deb; do dpkg-deb -f "$f" Package; done | grep -v '^libilos-desarrollo$' | paste -sd,)
P=systemd-sysv,systemd-resolved,systemd-timesyncd,systemd-zram-generator,dbus,udev,kmod,initramfs-tools,zstd,e2fsprogs,dosfstools,util-linux,login,passwd,sudo,locales,tzdata,ca-certificates,curl,less,nano,procps,psmisc,iproute2,iputils-ping,nftables
P=$P,network-manager,wpasupplicant,iw,wireless-regdb,modemmanager,libqmi-utils,qrtr-tools,rmtfs,tqftpserv,hexagonrpcd,81voltd,bluez,rfkill,dnsmasq-base
P=$P,pipewire,pipewire-pulse,pipewire-alsa,wireplumber,alsa-utils,alsa-ucm-conf,upower,polkitd,iio-sensor-proxy,evtest,python3-minimal
P=$P,libgl1-mesa-dri,mesa-vulkan-drivers,libegl1,libgles2,firmware-atheros,firmware-qcom-soc${EXTRAS:+,$EXTRAS}
[ -z "${LLAVE_PUB:-}" ] || P=$P,libilos-desarrollo
# El firmware del teléfono manda sobre el genérico: Debian no instala los que se repiten, tampoco al actualizar.
EXC=(); while read -r f; do EXC+=(--dpkgopt="path-exclude=/usr/lib/firmware/${f%.zst}"); done < <(cd "$FIRMWARE"; find . -name '*.zst' -printf '%P\n')
D=http://deb.debian.org/debian; C="main non-free-firmware"
FUENTES=("deb $D trixie $C" "deb $D trixie-updates $C" "deb $D trixie-backports $C" "deb http://security.debian.org/debian-security trixie-security $C")
! mountpoint -q "$R/proc" || { echo "ALTO: desmonta $R/proc"; exit 1; }
sudo rm -rf --one-file-system "$R"
sudo TMPDIR="$T/tmp" mmdebstrap --mode=root --variant=important --architectures=arm64 --aptopt='APT::Install-Recommends "false"' \
	--dpkgopt='path-exclude=/usr/share/doc/*' --dpkgopt='path-include=/usr/share/doc/*/copyright' --dpkgopt='path-exclude=/usr/share/man/*' "${EXC[@]}" \
	--include="$P,$PROPIOS" trixie "$R" "${FUENTES[@]}" "deb [trusted=yes] copy:$REPO ./"
printf '%s\n' "${FUENTES[@]}" | sudo tee "$R/etc/apt/sources.list" >/dev/null; sudo rm -rf "$R"/var/lib/apt/lists/*
sudo cp -r --no-preserve=ownership,mode "$FIRMWARE/." "$R/usr/lib/firmware/"; sudo mkdir -p "$R/usr/share/qcom"; sudo cp -r --no-preserve=ownership,mode "$SENSORES/." "$R/usr/share/qcom/"
sudo find "$R/usr/lib/firmware" "$R/usr/share/qcom" -name .DS_Store -delete
# Sin apagar el equipo por el porcentaje hasta validar el medidor con un día de uso
sudo sed -i 's/^AllowRiskyCriticalPowerAction=.*/AllowRiskyCriticalPowerAction=true/; s/^CriticalPowerAction=.*/CriticalPowerAction=Ignore/' "$R/etc/UPower/UPower.conf"
echo libilos | sudo tee "$R/etc/hostname" >/dev/null; printf '127.0.0.1 localhost\n127.0.1.1 libilos\n::1 localhost\n' | sudo tee "$R/etc/hosts" >/dev/null
printf '%s.UTF-8 UTF-8\n' es_MX es_AR es_CO es_ES es_US en_US | sudo tee "$R/etc/locale.gen" >/dev/null
printf '[zram0]\nzram-size = ram / 2\ncompression-algorithm = zstd\n' | sudo tee "$R/etc/systemd/zram-generator.conf" >/dev/null
for d in proc sys dev; do sudo mount --bind /$d "$R/$d"; done; trap 'for d in dev sys proc; do sudo umount "$R/$d"; done' EXIT
sudo chroot "$R" /bin/bash -eu <<'X'
export LANG=C DEBIAN_FRONTEND=noninteractive
locale-gen >/dev/null; echo LANG=es_MX.UTF-8 > /etc/locale.conf; ln -sf /usr/share/zoneinfo/America/Mexico_City /etc/localtime
# La cuenta del teléfono: siempre la misma y sin contraseña. El nombre visible lo pone cada persona.
useradd -m -u 10000 -s /bin/bash -c LibilOS libil
for g in sudo audio video render input netdev plugdev dialout bluetooth; do getent group $g >/dev/null; usermod -aG $g libil; done
systemctl disable -q systemd-networkd-wait-online NetworkManager-wait-online 2>/dev/null || true
depmod "$(ls /usr/lib/modules)"; rm -f /boot/initrd.img-*; update-initramfs -c -k "$(ls /usr/lib/modules)" 2>&1 | tail -3
[ -z "$(dpkg -C)" ]; apt-get clean
rm -f /etc/ssh/ssh_host_* /var/lib/systemd/random-seed /var/lib/dbus/machine-id; : > /etc/machine-id; find /var/log -type f -delete
X
[ -z "${LLAVE_PUB:-}" ] || { sudo install -d -m700 -o 10000 -g 10000 "$R/home/libil/.ssh"; sudo install -m600 -o 10000 -g 10000 "$LLAVE_PUB" "$R/home/libil/.ssh/authorized_keys"; }
{ echo "fecha $(date +%F)"; echo "kernel $(cat "$R"/usr/lib/modules/*/confirmacion)"; echo "desarrollo $([ -n "${LLAVE_PUB:-}" ] && echo si || echo no)"; sudo chroot "$R" dpkg-query -W; } | sudo tee "$R/usr/share/libilos-imagen.txt" >/dev/null
sudo du -xsh "$R"; echo RAIZ-LISTA
