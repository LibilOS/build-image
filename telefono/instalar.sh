#!/bin/sh
# En el teléfono, dentro de Debian y con administrador. No necesita Internet ni borra datos.
set -eu; cd "$(dirname "$0")"
[ "$(id -u)" = 0 ] || { echo "Ejecútalo con sudo"; exit 1; }
grep -q '^ID=debian' /etc/os-release || { echo "ALTO: esto es para LibilOS (Debian), no para el sistema de siempre"; exit 1; }
sha256sum -c --quiet SHA256SUMS || { echo "ALTO: la copia está dañada"; exit 1; }
[ "$(df -Pm / | awk 'NR==2{print $4}')" -gt 1200 ] || { echo "ALTO: falta espacio"; exit 1; }
export DEBIAN_FRONTEND=noninteractive LANG=C.UTF-8
# Sin listas de Internet: solo cuentan los paquetes de esta carpeta
mkdir -p listas/partial
apt-get -o Dir::State::Lists="$PWD/listas" install -y -q --reinstall --no-install-recommends --allow-downgrades "$PWD"/paquetes/*.deb > instalar.log 2>&1 || { tail -15 instalar.log; echo "NO SE INSTALÓ"; exit 1; }
systemctl enable libilos-sesion.service >/dev/null 2>&1; sync
echo "INSTALADO. Reinicia para terminar."
