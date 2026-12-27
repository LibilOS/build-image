#!/bin/sh
# Dentro de LibilOS: instala la ubicación por GPS, o la quita. `mide` hace una medición de 15 minutos, sin guardar la posición. Uso: gps.sh pone|quita|mide
set -eu; cd "$(dirname "$0")"
[ "$(id -u)" = 0 ] || { echo "Ejecútalo con sudo"; exit 1; }
sha256sum -c --quiet SHA256SUMS || { echo "Archivos dañados: no cambio nada"; exit 1; }
export DEBIAN_FRONTEND=noninteractive LANG=C.UTF-8
v() { dpkg-query -W -f '${Version}' "$1" 2>/dev/null; }
hace() { "$@" > instalar.log 2>&1 || { tail -15 instalar.log; echo "NO SE INSTALÓ BIEN. No reinicies; avísame."; exit 1; }; }
mide() {
	rm -f registro /run/libilos-gps/registro; systemctl stop libilos-mide-gps.service 2>/dev/null || true; systemctl reset-failed libilos-mide-gps.service 2>/dev/null || true
	install -d -m755 /run/libilos-gps; install -m755 mide-gps.py /run/libilos-gps/mide-gps.py
	systemctl stop libilos-gps.service 2>/dev/null || true
	systemd-run --quiet --collect --unit=libilos-mide-gps --property=TimeoutStopSec=20 python3 /run/libilos-gps/mide-gps.py
	echo "Encendiendo el GPS; puede tardar dos minutos..."
	i=0; while [ $i -lt 130 ] && ! grep -qE "LLEGAN DATOS|GPS apagado" registro 2>/dev/null; do sleep 1; i=$((i + 1)); cp /run/libilos-gps/registro registro 2>/dev/null || true; done
	cat registro
	if grep -q "LLEGAN DATOS" registro; then echo "MIDIENDO 15 minutos. Ya puedes desconectar el cable y salir."; else echo "EL GPS NO DA DATOS. No hace falta salir; avísame."; fi
}
case "${1:-}" in
mide) mide; exit 0 ;;
pone | quita) ;;
*) echo "Uso: $0 pone|quita|mide"; exit 1 ;;
esac
case "$(v libilos-base) $(v libilos-shell) $(v libilos-maps)" in "0.5.0 0.5.3 0.1.0" | "0.5.1 0.5.4 0.1.1" | "0.6.0 0.5.4 0.1.1") ;; *) echo "Versiones inesperadas: no cambio nada"; exit 1 ;; esac
if [ "$1" = pone ]; then hace dpkg --force-confold -i nuevo/*.deb
else hace dpkg --force-downgrade --force-confold -i antes/*.deb; rm -f /etc/geoclue/conf.d/50-libilos-ubicacion.conf; fi
[ -z "$(dpkg -C)" ] || { dpkg -C; echo "QUEDÓ INCOMPLETO. No reinicies; avísame."; exit 1; }
sync; echo "libilos-base $(v libilos-base), libilos-shell $(v libilos-shell), libilos-maps $(v libilos-maps), libilos-weather $(v libilos-weather), libilos-camera $(v libilos-camera)"
[ "$1" = quita ] || systemd-analyze verify /usr/lib/systemd/system/libilos-gps.socket /usr/lib/systemd/system/libilos-gps.service 2>&1 | grep -i libilos-gps || true
echo "LISTO: $1. Reinicia para terminar."
