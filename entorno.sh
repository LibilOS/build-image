#!/bin/bash
# En la VM: entorno de compilación sobre la misma raíz Debian del teléfono, sin modificarla.
set -eu; R=~/raiz; O=~/obra; mkdir -p $O/{arriba,trabajo,raiz}
mountpoint -q $O/raiz || sudo mount -t overlay overlay -o lowerdir=$R,upperdir=$O/arriba,workdir=$O/trabajo $O/raiz
for d in proc sys dev; do mountpoint -q $O/raiz/$d || sudo mount --bind /$d $O/raiz/$d; done
sudo mkdir -p $O/raiz/trabajo; mountpoint -q $O/raiz/trabajo || sudo mount --bind /trabajo $O/raiz/trabajo
sudo cp -L --remove-destination /etc/resolv.conf $O/raiz/etc/resolv.conf
sudo chroot $O/raiz bash -eu -c 'export DEBIAN_FRONTEND=noninteractive LANG=C; apt-get update -q | tail -2
apt-get install -y -q --no-install-recommends cargo rustc cmake ninja-build g++ pkg-config qt6-base-dev qt6-declarative-dev qt6-svg-dev qt6-wayland-dev liblayershellqtinterface-dev build-essential dpkg-dev debhelper libasound2-dev >/tmp/apt.log 2>&1 || { tail -15 /tmp/apt.log; exit 1; }
rustc --version; dpkg-query -W qt6-base-dev liblayershellqtinterface-dev; for p in phoc pulseaudio-utils libglib2.0-bin rtkit qml6-module-qtquick-window qml6-module-qtquick-shapes qt6-wayland qt6-svg-plugins gnome-calculator gnome-clocks grim; do echo "$p $(apt-cache policy $p | sed -n 3p)"; done'
df -h ~ | tail -1; echo ENTORNO-LISTO
