#!/bin/sh
# Vuelve a las versiones que había antes de completo.sh. Conserva fotos, notas, mensajes y demás archivos.
set -eu; cd "$(dirname "$0")"; trap '' HUP
[ "$(id -u)" = 0 ] || { echo "Ejecútalo con sudo"; exit 1; }
[ -e antes/listo ] || { echo "No hay nada que deshacer"; exit 1; }
export DEBIAN_FRONTEND=noninteractive LANG=C.UTF-8
dpkg --force-confnew --force-downgrade --force-depends -i antes/*.deb > volver.log 2>&1 || { tail -15 volver.log; exit 1; }
quita=$(for p in $(cat nuevos.txt); do dpkg-query -W -f '${db:Status-Status} ${Package}\n' "$p" 2>/dev/null; done | awk '$1=="installed"{print $2}' | sort -u)
[ -z "$quita" ] || dpkg --remove $quita >> volver.log 2>&1 || { tail -15 volver.log; exit 1; }
systemctl daemon-reload; systemctl enable libilos-sesion.service >/dev/null 2>&1; sync
[ -z "$(dpkg -C)" ] && echo "RESTAURADO. Reinicia para terminar."
