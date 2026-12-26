#!/bin/bash
# Base Debian 13 de LibilOS para miatoll. Se ejecuta en la máquina virtual.
set -eu; cd "$(dirname "$0")"; T=~/raiz-tmp; mkdir -p $T
P=systemd-sysv,systemd-resolved,systemd-timesyncd,systemd-zram-generator,dbus,udev,kmod,initramfs-tools,zstd,e2fsprogs,dosfstools,util-linux,login,passwd,sudo,locales,tzdata,ca-certificates,curl,less,nano,procps,psmisc,iproute2,iputils-ping,nftables,openssh-server
P=$P,network-manager,wpasupplicant,iw,wireless-regdb,modemmanager,libqmi-utils,qrtr-tools,rmtfs,tqftpserv,hexagonrpcd,bluez,rfkill
P=$P,pipewire,pipewire-pulse,pipewire-alsa,wireplumber,alsa-utils,alsa-ucm-conf,upower,polkitd,iio-sensor-proxy,evtest,python3-minimal
P=$P,libgl1-mesa-dri,mesa-vulkan-drivers,libegl1,libgles2,kmscube
P=$P,firmware-atheros,firmware-qcom-soc
time sudo TMPDIR=$T mmdebstrap --mode=root --variant=important --architectures=arm64 --components=main,non-free-firmware \
 --aptopt='APT::Install-Recommends "false"' --include=$P --dpkgopt='path-exclude=/usr/share/doc/*' --dpkgopt='path-include=/usr/share/doc/*/copyright' --dpkgopt='path-exclude=/usr/share/man/*' \
 trixie salida/debian-base.tar "deb http://deb.debian.org/debian trixie main non-free-firmware" "deb http://deb.debian.org/debian trixie-updates main non-free-firmware" "deb http://deb.debian.org/debian trixie-backports main non-free-firmware" "deb http://security.debian.org/debian-security trixie-security main non-free-firmware"
ls -l salida
