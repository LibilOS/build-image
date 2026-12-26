#!/bin/sh
# Dentro de LibilOS: instala las direcciones de fábrica de Wi-Fi y Bluetooth, o vuelve a la versión anterior.
# El Bluetooth queda listo al momento; el Wi-Fi cambia al reiniciar. Uso: direcciones.sh pone|quita
set -eu; cd "$(dirname "$0")"
[ "$(id -u)" = 0 ] || { echo "Ejecútalo con sudo"; exit 1; }
sha256sum -c --quiet SHA256SUMS || { echo "Archivos dañados: no cambio nada"; exit 1; }
export DEBIAN_FRONTEND=noninteractive LANG=C.UTF-8
S=libilos-direcciones.service
v() { dpkg-query -W -f '${Version}' libilos-base; }
pon() { dpkg --force-downgrade --force-confold -i "$1" > instalar.log 2>&1 || { tail -15 instalar.log; echo "NO SE INSTALÓ BIEN. No reinicies; avísame."; exit 1; }; }
case "${1:-}" in
pone)
	case "$(v)" in 0.4.1 | 0.5.0) ;; *) echo "Versión inesperada: no cambio nada"; exit 1 ;; esac
	pon libilos-base_0.5.0_arm64.deb
	if systemd-analyze verify graphical.target 2>&1 | grep -i "cycle"; then echo "NO ARRANCARÁ SOLO. Avísame."; exit 1; fi
	systemctl restart $S
	for i in $(seq 1 15); do [ "$(systemctl is-active $S)" = active ] || break; sleep 1; done
	systemctl show $S -p Result; journalctl -u $S -b --no-pager -o cat | tail -4
	/usr/lib/libilos/libilos-direcciones --consultar
	[ -s /run/systemd/network/70-libilos-wifi.link ] || { echo "FALTA LA REGLA DEL WI-FI. Avísame."; exit 1; } ;;
quita)
	systemctl disable --now $S 2>/dev/null || true
	rm -f /run/systemd/network/70-libilos-wifi.link
	pon libilos-base_0.4.1_arm64.deb ;;
*) echo "Uso: $0 pone|quita"; exit 1 ;;
esac
[ -z "$(dpkg -C)" ] || { dpkg -C; echo "QUEDÓ INCOMPLETO. No reinicies; avísame."; exit 1; }
sync; echo "libilos-base $(v)"; echo "LISTO: $1. Reinicia para terminar."
