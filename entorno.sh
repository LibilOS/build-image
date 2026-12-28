#!/bin/bash
# En la VM o Linux: entorno de compilación sobre la raíz Debian, sin modificarla.
set -eu
L=${LIBILOS_ROOT:-$(cd "$(dirname "$0")/../.." && pwd)}
R=${RAIZ:-$HOME/raiz}; O=${OBRA:-$HOME/obra}; mkdir -p "$O"/{arriba,trabajo,raiz}
mountpoint -q "$O/raiz" || sudo mount -t overlay overlay -o "lowerdir=$R,upperdir=$O/arriba,workdir=$O/trabajo" "$O/raiz"
for d in proc sys dev dev/shm dev/pts; do mountpoint -q "$O/raiz/$d" || sudo mount --bind "/$d" "$O/raiz/$d"; done
sudo mkdir -p "$O/raiz/trabajo/libilos"
mountpoint -q "$O/raiz/trabajo/libilos" || sudo mount --bind "$L" "$O/raiz/trabajo/libilos"
sudo cp -L --remove-destination /etc/resolv.conf $O/raiz/etc/resolv.conf
sudo chroot $O/raiz bash -eu -c 'export DEBIAN_FRONTEND=noninteractive LANG=C; apt-get update -q | tail -2
apt-get install -y -q --no-install-recommends cargo rustc cmake ninja-build g++ pkg-config qt6-base-dev qt6-declarative-dev qt6-svg-dev qt6-wayland-dev liblayershellqtinterface-dev build-essential dpkg-dev debhelper libasound2-dev libsqlite3-dev qt6-multimedia-dev qt6-positioning-dev libpam0g-dev qml6-module-qtquick qml6-module-qtquick-window qml6-module-qtquick-shapes qml6-module-qtquick-controls qml6-module-qtquick-layouts qml6-module-qtwebengine qml6-module-qtwebview qml6-module-qtmultimedia qml6-module-qtquick-effects qml6-module-qtquick-dialogs qml6-module-qtpositioning qml6-module-qttest qt6-svg-plugins qt6-image-formats-plugins qt6-wayland qt6-multimedia-dev layer-shell-qt grim phoc sway wtype python3 sudo dbus-user-session wireplumber pipewire pipewire-pulse pipewire-alsa pulseaudio-utils gstreamer1.0-tools gstreamer1.0-plugins-base gstreamer1.0-plugins-good gstreamer1.0-plugins-bad gstreamer1.0-plugins-ugly gstreamer1.0-libav gstreamer1.0-pipewire gstreamer1.0-pulseaudio ffmpeg wpasupplicant iw dnsmasq-base network-manager bluez modemmanager flatpak locales wf-recorder xdg-utils shared-mime-info desktop-file-utils libglib2.0-bin fonts-noto-core fonts-noto-mono fonts-noto-color-emoji libimage-exiftool-perl poppler-utils qrencode zbar-tools gocryptfs age unzip zip python3-dbus python3-gi >/tmp/apt.log 2>&1 || { tail -15 /tmp/apt.log; exit 1; }
rustc --version; dpkg-query -W qt6-base-dev liblayershellqtinterface-dev; for p in phoc pulseaudio-utils libglib2.0-bin rtkit qml6-module-qtquick-window qml6-module-qtquick-shapes qt6-wayland qt6-svg-plugins gnome-calculator gnome-clocks grim; do echo "$p $(apt-cache policy $p | sed -n 3p)"; done'
df -h ~ | tail -1; echo ENTORNO-LISTO
