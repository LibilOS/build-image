#!/bin/sh
# Dentro de LibilOS: añade el sonido por Bluetooth, o lo quita. Empieza a funcionar al reiniciar. Uso: audiobt.sh pone|quita
set -eu; cd "$(dirname "$0")"
[ "$(id -u)" = 0 ] || { echo "Ejecútalo con sudo"; exit 1; }
sha256sum -c --quiet SHA256SUMS || { echo "Archivos dañados: no cambio nada"; exit 1; }
export DEBIAN_FRONTEND=noninteractive LANG=C.UTF-8
v() { dpkg-query -W -f '${Version}' "$1" 2>/dev/null; }
hace() { "$@" > instalar.log 2>&1 || { tail -15 instalar.log; echo "NO SE INSTALÓ BIEN. No reinicies; avísame."; exit 1; }; }
case "${1:-}" in
pone)
	case "$(v libilos-session) $(v libilos-voz) $(v pipewire)" in "0.2.0 0.2.0 1.4.2-1" | "0.2.1 0.2.1 1.4.2-1") ;; *) echo "Versiones inesperadas: no cambio nada"; exit 1 ;; esac
	hace dpkg --force-confold -i nuevo/*.deb ;;
quita)
	hace dpkg -r libspa-0.2-bluetooth libldacbt-abr2
	hace dpkg --force-downgrade --force-confold -i antes/*.deb ;;
*) echo "Uso: $0 pone|quita"; exit 1 ;;
esac
[ -z "$(dpkg -C)" ] || { dpkg -C; echo "QUEDÓ INCOMPLETO. No reinicies; avísame."; exit 1; }
sync; echo "libilos-session $(v libilos-session), libilos-voz $(v libilos-voz), Bluetooth: $(v libspa-0.2-bluetooth || echo no)"; echo "LISTO: $1. Reinicia para terminar."
