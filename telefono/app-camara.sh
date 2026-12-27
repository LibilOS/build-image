#!/bin/sh
# Dentro de LibilOS: la app Cámara que lee con libcamera, o la de antes. Uso: app-camara.sh pone|quita
set -eu; cd "$(dirname "$0")"
[ "$(id -u)" = 0 ] || { echo "Ejecútalo con sudo"; exit 1; }
sha256sum -c --quiet SHA256SUMS || { echo "Archivos dañados: no cambio nada"; exit 1; }
export DEBIAN_FRONTEND=noninteractive LANG=C.UTF-8
v() { dpkg-query -W -f '${Version}' "$1" 2>/dev/null || true; }
hace() { "$@" > instalar.log 2>&1 || { tail -15 instalar.log; echo "NO SE INSTALÓ BIEN. Avísame."; exit 1; }; }
case "$(v libilos-camera)" in 0.1.1 | 0.2.0) ;; *) echo "Versión inesperada de Cámara: no cambio nada"; exit 1 ;; esac
[ "$(v libcamera0.4)" = 0.4.0-7 ] || { echo "Versión inesperada de libcamera: no cambio nada"; exit 1; }
case "${1:-}" in
pone) hace dpkg --force-confold -i nuevo/*.deb ;;
quita) hace dpkg --force-downgrade --force-confold -i antes/*.deb; [ -z "$(v libcamera-ipa)" ] || hace dpkg -r libcamera-ipa ;;
*) echo "Uso: $0 pone|quita"; exit 1 ;;
esac
[ -z "$(dpkg -C)" ] || { dpkg -C; echo "QUEDÓ INCOMPLETO. Avísame."; exit 1; }
sync; echo "libilos-camera $(v libilos-camera)"; echo "LISTO: $1. Cierra Cámara si estaba abierta y ábrela de nuevo; no hace falta reiniciar."
