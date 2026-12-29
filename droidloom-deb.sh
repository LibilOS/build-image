#!/bin/bash
# Convierte una versión fijada de los paquetes aarch64 de Droidloom (Arch Linux ARM)
# en paquetes .deb nativos de Debian 13 (arm64) listos para LibilOS.
# Uso: bash build/image/droidloom-deb.sh
set -euo pipefail

BASE_VER=${DROIDLOOM_BASE_VER:-0.1.0-49}
IMG_VER=${DROIDLOOM_IMG_VER:-0.1.0-74}
RT_VER=${DROIDLOOM_RT_VER:-0.1.0-74}
URL_BASE="https://github.com/denialwm/droidloom/releases/download/packages"

RAIZ="$(cd "$(dirname "$0")/../.." && pwd)"
SALIDA="${SALIDA:-$RAIZ/salida}"
CACHE="${DROIDLOOM_CACHE:-${TMPDIR:-/tmp}/droidloom-cache}"
TRAB="$(mktemp -d "${TMPDIR:-/tmp}/droidloom-deb.XXXXXX")"
trap 'rm -rf "$TRAB"' EXIT

mkdir -p "$SALIDA" "$CACHE"

bajar() {
	local f="$1"
	if [ ! -s "$CACHE/$f" ]; then
		echo "== Descargando $f =="
		curl -fL --retry 3 "$URL_BASE/$f" -o "$CACHE/$f.parcial"
		mv "$CACHE/$f.parcial" "$CACHE/$f"
	else
		echo "== Usando caché: $f =="
	fi
}

extraer() {
	local f="$1" dst="$2"
	rm -rf "$dst" && mkdir -p "$dst"
	tar --zstd -xf "$CACHE/$f" -C "$dst"
	rm -rf "$dst"/.PKGINFO "$dst"/.MTREE "$dst"/.BUILDINFO "$dst"/.INSTALL "$dst"/usr/share/libalpm
}

tam_kb() {
	du -sk --exclude=DEBIAN "$1" | awk '{print $1}'
}

BASE_PKG="droidloom-base-${BASE_VER}-aarch64.pkg.tar.zst"
IMG_PKG="droidloom-image-${IMG_VER}-aarch64.pkg.tar.zst"
RT_PKG="droidloom-runtime-${RT_VER}-aarch64.pkg.tar.zst"

bajar "$BASE_PKG"
bajar "$IMG_PKG"
bajar "$RT_PKG"

# 1. droidloom-base (imágenes EROFS ya comprimidas -> -Znone ahorra minutos)
echo "== Empaquetando droidloom-base_${BASE_VER}_arm64.deb =="
P="$TRAB/base"
extraer "$BASE_PKG" "$P"
mkdir -p "$P/DEBIAN"
cat > "$P/DEBIAN/control" <<EOF
Package: droidloom-base
Version: ${BASE_VER}
Architecture: arm64
Maintainer: LibilOS <dev@libilos.org>
Installed-Size: $(tam_kb "$P")
Section: otherosfs
Priority: optional
Homepage: https://github.com/denialwm/droidloom
Description: Imagen base Android de Droidloom (arm64)
 Empaquetada desde los artefactos oficiales aarch64 de Droidloom para Debian 13.
EOF
dpkg-deb --root-owner-group -Znone -b "$P" "$SALIDA/droidloom-base_${BASE_VER}_arm64.deb"
rm -rf "$P"

# 2. droidloom-image
echo "== Empaquetando droidloom-image_${IMG_VER}_arm64.deb =="
P="$TRAB/image"
extraer "$IMG_PKG" "$P"
mkdir -p "$P/DEBIAN"
cat > "$P/DEBIAN/control" <<EOF
Package: droidloom-image
Version: ${IMG_VER}
Architecture: arm64
Maintainer: LibilOS <dev@libilos.org>
Installed-Size: $(tam_kb "$P")
Depends: droidloom-base (= ${BASE_VER})
Section: otherosfs
Priority: optional
Homepage: https://github.com/denialwm/droidloom
Description: Capa de sistema Android de Droidloom (arm64)
 Empaquetada desde los artefactos oficiales aarch64 de Droidloom para Debian 13.
EOF
dpkg-deb --root-owner-group -Znone -b "$P" "$SALIDA/droidloom-image_${IMG_VER}_arm64.deb"
rm -rf "$P"

# 3. droidloom-runtime (con los hooks Debian oficiales de Droidloom)
echo "== Empaquetando droidloom-runtime_${RT_VER}_arm64.deb =="
P="$TRAB/runtime"
extraer "$RT_PKG" "$P"
mkdir -p "$P/DEBIAN"
cat > "$P/DEBIAN/control" <<EOF
Package: droidloom-runtime
Version: ${RT_VER}
Architecture: arm64
Maintainer: LibilOS <dev@libilos.org>
Installed-Size: $(tam_kb "$P")
Depends: droidloom-image (= ${IMG_VER}), libc6 (>= 2.39), libgcc-s1, libgbm1, libdrm2, libwayland-client0, libwayland-server0, libxkbcommon0, libpipewire-0.3-0t64, libvulkan1, pipewire, systemd, polkitd, pkexec, util-linux, e2fsprogs, iproute2, nftables, iptables, adb, kmod, tar, zstd
Recommends: wireplumber, mesa-vulkan-drivers
Section: otherosfs
Priority: optional
Homepage: https://github.com/denialwm/droidloom
Description: Aplicaciones Android en ventanas Wayland nativas (Droidloom arm64)
 Empaquetado desde los artefactos oficiales aarch64 de Droidloom para Debian 13.
EOF

if [ -f "$P/etc/xdg/menus/applications-merged/droidloom.menu" ]; then
	echo "/etc/xdg/menus/applications-merged/droidloom.menu" > "$P/DEBIAN/conffiles"
fi

cat > "$P/DEBIAN/preinst" <<'EOF'
#!/bin/sh
set -e
[ ! -x /usr/lib/droidloom/droidloom-package-helper ] || /usr/lib/droidloom/droidloom-package-helper before-upgrade
EOF

cat > "$P/DEBIAN/postinst" <<'EOF'
#!/bin/sh
set -e
if [ "$1" = configure ] && [ -x /usr/lib/droidloom/droidloom-package-helper ]; then
  if [ -d /run/systemd/system ]; then
    systemctl daemon-reload
    deb-systemd-invoke --user daemon-reload || :
  fi
  /usr/lib/droidloom/droidloom-package-helper after-install
fi
EOF

cat > "$P/DEBIAN/prerm" <<'EOF'
#!/bin/sh
set -e
[ "$1" != remove ] || /usr/lib/droidloom/droidloom-package-helper before-remove
EOF

chmod 755 "$P/DEBIAN/preinst" "$P/DEBIAN/postinst" "$P/DEBIAN/prerm"
dpkg-deb --root-owner-group -Zzstd -b "$P" "$SALIDA/droidloom-runtime_${RT_VER}_arm64.deb"
rm -rf "$P"

ls -lh "$SALIDA"/droidloom-*_arm64.deb
