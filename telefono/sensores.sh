#!/bin/sh
# Dentro de LibilOS: instala el servicio de sensores y la Shell que lo usa, o vuelve a las versiones anteriores.
# No reinicia nada en uso: la Shell nueva entra al reiniciar el teléfono. Uso: sensores.sh pone|quita
set -eu; cd "$(dirname "$0")"
[ "$(id -u)" = 0 ] || { echo "Ejecútalo con sudo"; exit 1; }
sha256sum -c --quiet SHA256SUMS || { echo "Archivos dañados: no cambio nada"; exit 1; }
export DEBIAN_FRONTEND=noninteractive LANG=C.UTF-8
v() { dpkg-query -W -f '${Version}' "$1"; }
pon() { dpkg --force-downgrade --force-confold -i "$@" > instalar.log 2>&1 || { tail -15 instalar.log; echo "NO SE INSTALÓ BIEN. No reinicies; avísame."; exit 1; }; }
case "${1:-}" in
pone)
	case "$(v libilos-base) $(v libilos-shell)" in "0.3.0 0.5.1" | "0.4.0 0.5.2" | "0.4.1 0.5.2") ;; *) echo "Versiones inesperadas: no cambio nada"; exit 1 ;; esac
	pon nuevo/*.deb
	# Un orden circular haría que systemd lo descarte al arrancar, aunque ahora funcione.
	if systemd-analyze verify graphical.target 2>&1 | grep -i "cycle"; then echo "NO ARRANCARÁ SOLO. Avísame."; exit 1; fi
	systemctl restart libilos-sensores.service; sleep 5; systemctl is-active libilos-sensores.service ;;
quita)
	systemctl disable --now libilos-sensores.service 2>/dev/null || true
	pon antes/*.deb ;;
*) echo "Uso: $0 pone|quita"; exit 1 ;;
esac
[ -z "$(dpkg -C)" ] || { dpkg -C; echo "QUEDÓ INCOMPLETO. No reinicies; avísame."; exit 1; }
sync; echo "libilos-base $(v libilos-base), libilos-shell $(v libilos-shell), libilos-settings $(v libilos-settings)"; echo "LISTO: $1. Reinicia para terminar."
