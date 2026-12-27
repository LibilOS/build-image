#!/bin/sh
# Dentro de LibilOS: instala la lectura de etiquetas NFC, o la quita. Necesita el NFC en el kernel (nfc.sh pone). Uso: etiquetas.sh pone|quita
set -eu; cd "$(dirname "$0")"
[ "$(id -u)" = 0 ] || { echo "Ejecútalo con sudo"; exit 1; }
sha256sum -c --quiet SHA256SUMS || { echo "Archivos dañados: no cambio nada"; exit 1; }
export DEBIAN_FRONTEND=noninteractive LANG=C.UTF-8; P="base shell settings kit"
v() { dpkg-query -W -f '${Version}' "libilos-$1" 2>/dev/null; }
van() { for p in $P; do printf 'libilos-%s %s  ' "$p" "$(v "$p")"; done; }
hace() { "$@" > instalar.log 2>&1 || { tail -15 instalar.log; echo "NO SE INSTALÓ BIEN. No reinicies; avísame."; exit 1; }; }
case "${1:-}" in pone | quita) ;; *) echo "Uso: $0 pone|quita"; exit 1 ;; esac
case "$(v base) $(v shell) $(v settings) $(v kit)" in "0.6.0 0.5.4 0.1.1 0.1.0" | "0.7.0 0.5.5 0.1.2 0.1.1") ;; *) van; echo "Versiones inesperadas: no cambio nada"; exit 1 ;; esac
if [ "$1" = pone ]; then
	[ -d /sys/class/nfc/nfc0 ] || { echo "Falta antes: nfc.sh pone, y reiniciar"; exit 1; }
	hace dpkg --force-confold -i nuevo/*.deb
else
	systemctl disable --now libilos-nfc.service 2>/dev/null || true
	hace dpkg --force-downgrade --force-confold -i antes/*.deb
fi
[ -z "$(dpkg -C)" ] || { dpkg -C; echo "QUEDÓ INCOMPLETO. No reinicies; avísame."; exit 1; }
sync; van; echo
if [ "$1" = pone ]; then
	systemctl reload dbus.service 2>/dev/null || true
	systemctl start libilos-nfc.service || true
	[ "$(systemctl is-active libilos-nfc.service)" = active ] || { journalctl -u libilos-nfc -n 5 --no-pager; echo "El servicio no arrancó; avísame."; exit 1; }
fi
echo "LISTO: $1. Reinicia para terminar."
