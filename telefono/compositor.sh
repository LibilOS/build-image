#!/bin/sh
# Dentro de LibilOS: prueba el compositor propio unos minutos y vuelve solo a phoc. No instala nada.
# El cambio vive en /run: cualquier reinicio arranca con phoc. Uso: compositor.sh prueba [minutos] | vuelve
set -eu; cd "$(dirname "$0")"
[ "$(id -u)" = 0 ] || { echo "Ejecútalo con sudo"; exit 1; }
S=libilos-sesion.service; R=/run/systemd/system/$S.d; F=/var/lib/libilos-prueba; T=libilos-prueba-fin
REINICIA="systemctl reboot"
case "${1:-}" in
prueba)
	m=${2:-10}; case "$m" in [1-9] | [1-5][0-9]) ;; *) echo "Minutos: de 1 a 59"; exit 1 ;; esac
	sha256sum -c --quiet SHA256SUMS || { echo "Archivos dañados: no cambio nada"; exit 1; }
	[ ! -e /usr/lib/libilos/compositor ] || { echo "El compositor propio ya es el fijo: no hace falta la prueba"; exit 1; }
	[ ! -e "$R" ] || { echo "Ya hay una prueba en marcha. Para terminarla: compositor.sh vuelve"; exit 1; }
	[ "$(systemctl is-active $S)" = active ] || { echo "La interfaz no está abierta: no cambio nada"; exit 1; }
	ldd ./libilos-compositor | grep "not found" && { echo "Faltan bibliotecas: no cambio nada"; exit 1; }
	rm -rf $F; mkdir -p $F; cp libilos-compositor compositor.sh $F/; chmod 755 $F $F/*
	# La vuelta se programa antes de cambiar nada.
	systemctl stop $T.timer 2>/dev/null || true; systemctl reset-failed $T.service 2>/dev/null || true
	systemd-run -q --unit=$T --on-active="${m}min" --timer-property=AccuracySec=1s /bin/sh $F/compositor.sh vuelve
	date +%s > $F/desde
	mkdir -p $R # Desde aquí la vuelta sabe que hay prueba, aunque se corte la conexión.
	systemctl stop $S
	# Si se cierra o se cae, no insiste: vuelve a phoc enseguida.
	cat > $R/prueba.conf <<X
[Unit]
OnFailure=$T.service
OnSuccess=$T.service
[Service]
ExecStart=
ExecStart=$F/libilos-compositor -C /etc/libilos/phoc.ini -E /usr/lib/libilos/sesion
Restart=no
TimeoutStopSec=8
X
	systemctl daemon-reload; systemctl reset-failed $S 2>/dev/null || true
	systemctl start $S || true
	sleep 6
	if [ -e "$R" ] && [ "$(systemctl is-active $S)" = active ] && pgrep -x libilos-shell > /dev/null; then
		echo "EN PRUEBA: compositor propio durante $m min. Vuelve solo a phoc a las $(date -d "+$m min" +%H:%M)."
	else
		echo "NO AGUANTÓ: vuelve solo a phoc en unos segundos. Avísame y leo el registro."
	fi
	;;
vuelve)
	[ -e "$R" ] || { echo "No hay ninguna prueba en marcha"; exit 0; }
	exec 9> /run/libilos-prueba.turno; flock -n 9 || { echo "Ya está volviendo"; exit 0; }
	rm -rf "$R"; systemctl daemon-reload
	# Si la pantalla o el controlador se quedaron trabados, solo un reinicio lo arregla; y arranca con phoc.
	timeout 25 systemctl stop $S || true
	systemctl stop getty@tty1.service 2>/dev/null || true; systemctl reset-failed $S 2>/dev/null || true
	timeout 25 systemctl start $S || true
	bien=0; for i in 1 2 3 4 5 6 7 8 9 10; do sleep 1; if pgrep -x phoc > /dev/null && pgrep -x libilos-shell > /dev/null; then bien=1; else bien=0; fi; done
	d=$(cat $F/desde 2>/dev/null || echo 0)
	{ echo "fin $(date) bien=$bien"; journalctl -u $S --since "@$d" --no-pager -o short-precise; echo ==== compositor; journalctl _COMM=libilos-composi --since "@$d" --no-pager -o short-precise; echo ==== kernel; journalctl -k --since "@$d" --no-pager -o short-precise; } > $F/registro.txt 2>&1 || true
	cp $F/registro.txt /home/libil/compositor/registro.txt 2>/dev/null && chown libil: /home/libil/compositor/registro.txt || true
	sync
	if [ $bien = 1 ]; then echo "LISTO: phoc otra vez."; systemctl stop $T.timer 2>/dev/null || true
	else echo "phoc no volvió: reinicio"; $REINICIA; fi
	;;
*) echo "Uso: $0 prueba [minutos] | vuelve"; exit 1 ;;
esac
