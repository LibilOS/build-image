#!/bin/sh
# Dentro de LibilOS: la voz de las llamadas por el auricular, o como antes. Empieza a funcionar al reiniciar. Uso: auricular.sh pone|quita
set -eu; cd "$(dirname "$0")"
[ "$(id -u)" = 0 ] || { echo "Ejecútalo con sudo"; exit 1; }
sha256sum -c --quiet SHA256SUMS || { echo "Archivos dañados: no cambio nada"; exit 1; }
export DEBIAN_FRONTEND=noninteractive LANG=C.UTF-8
v() { dpkg-query -W -f '${Version}' "$1" 2>/dev/null; }
hace() { "$@" > instalar.log 2>&1 || { tail -15 instalar.log; echo "NO SE INSTALÓ BIEN. No reinicies; avísame."; exit 1; }; }
case "$(v libilos-shell) $(v libilos-voz)" in "0.5.2 0.2.1" | "0.5.3 0.3.0") ;; *) echo "Versiones inesperadas: no cambio nada"; exit 1 ;; esac
case "${1:-}" in
pone) hace dpkg --force-confold -i nuevo/*.deb ;;
quita) hace dpkg --force-downgrade --force-confold -i antes/*.deb ;;
*) echo "Uso: $0 pone|quita"; exit 1 ;;
esac
[ -z "$(dpkg -C)" ] || { dpkg -C; echo "QUEDÓ INCOMPLETO. No reinicies; avísame."; exit 1; }
sync; echo "libilos-shell $(v libilos-shell), libilos-voz $(v libilos-voz)"; echo "LISTO: $1. Reinicia para terminar."
