#!/bin/sh
# En el teléfono, con administrador: instala LibilOS completo sin Internet. No borra datos y guarda cómo volver.
set -eu; cd "$(dirname "$0")"; trap '' HUP
[ "$(id -u)" = 0 ] || { echo "Ejecútalo con sudo"; exit 1; }
grep -q '^ID=debian' /etc/os-release || { echo "ALTO: esto es para LibilOS (Debian)"; exit 1; }
echo "1/4 Revisando la copia"
sha256sum -c --quiet SHA256SUMS || { echo "ALTO: la copia está dañada"; exit 1; }
[ "$(df -Pm / | awk 'NR==2{print $4}')" -gt 3000 ] || { echo "ALTO: falta espacio"; exit 1; }
export DEBIAN_FRONTEND=noninteractive LANG=C.UTF-8
echo "2/4 Guardando lo actual"
# Una segunda ejecución no debe pisar la copia buena.
if [ ! -e antes/listo ]; then
	(umask 077; tar -C / --ignore-failed-read -czf antes/ajustes.tgz etc/libilos etc/NetworkManager home/libil/.config $(cd /; ls -d var/lib/private/libilos-* var/lib/libilos-* 2>/dev/null) 2>antes/copia.log)
	dpkg-query -W > antes/lista.txt; touch antes/listo
fi
echo "3/4 Instalando 251 paquetes; tarda unos minutos y la pantalla puede parpadear"
mkdir -p listas/partial
apt-get -o Dir::State::Lists="$PWD/listas" -o APT::Sandbox::User=root -o Dpkg::Options::=--force-confnew install -y -q --no-install-recommends --no-remove "$PWD"/paquetes/*.deb > instalar.log 2>&1 || { tail -15 instalar.log; echo "NO SE INSTALÓ. No reinicies; avísame."; exit 1; }
echo "4/4 Comprobando"
[ -z "$(dpkg -C)" ] || { dpkg -C; echo "QUEDÓ INCOMPLETO. No reinicies; avísame."; exit 1; }
systemctl enable libilos-sesion.service >/dev/null 2>&1; sync
echo "INSTALADO. Reinicia para terminar."
