#!/bin/sh
# Con administrador: reinicia solo la interfaz y anota durante 60 s quién es dueño de la pantalla. No cambia ajustes.
[ "$(id -u)" = 0 ] || { echo "Ejecútalo con sudo"; exit 1; }
S=/tmp/diag-pantalla; rm -rf $S; mkdir -m 755 $S; C=/sys/kernel/debug/dri/0/clients
trap 'systemctl service-log-level systemd-logind info; chmod -R a+rX $S' EXIT
cat $C > $S/congelada.txt 2>&1; date +%T > $S/hora.txt
journalctl -b -o short-monotonic --no-pager | grep -v "chan info" > $S/arranque.txt
systemctl service-log-level systemd-logind debug
desde=$(date '+%F %T'); systemctl restart libilos-sesion.service
echo "Interfaz reiniciada. Si ves imagen, desbloquea y usa el teléfono durante un minuto."
i=0; antes=
while [ $i -lt 400 ]; do
	a=$(cat $C 2>/dev/null); v=$(cat /sys/class/tty/tty0/active)
	[ "$a$v" = "$antes" ] || { { cut -d' ' -f1 /proc/uptime; echo "$v"; echo "$a"; echo; } >> $S/duenos.txt; antes="$a$v"; }
	i=$((i+1)); sleep 0.15
done
journalctl -b -o short-monotonic --no-pager --since "$desde" | grep -v "chan info" > $S/sesion.txt
echo "LISTO. Ya puedo leer el resultado."
