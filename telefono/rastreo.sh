#!/bin/sh
# PROVISIONAL. Con administrador: rastreo.sh pone | quita. Vigila tres minutos por arranque quién suelta la pantalla
# y, si se queda sin dueño, reinicia la interfaz una sola vez.
U=/etc/systemd/system/libilos-rastreo.service; P=/usr/local/lib/libilos-rastreo; S=/var/log/libilos-rastreo
[ "$(id -u)" = 0 ] || { echo "Ejecútalo con sudo"; exit 1; }
case ${1:-} in
pone)
	install -D -m 755 "$0" $P
	printf '[Unit]\nDescription=Rastreo provisional de la pantalla\nAfter=systemd-udevd.service sys-kernel-debug.mount sys-kernel-tracing.mount\nWants=sys-kernel-debug.mount\nBefore=libilos-sesion.service\n[Service]\nType=notify\nNotifyAccess=all\nTimeoutStartSec=8\nExecStart=%s vigila\n[Install]\nWantedBy=graphical.target\n' $P > $U
	systemctl daemon-reload; systemctl enable -q libilos-rastreo.service && echo "PUESTO. Actuará en el próximo arranque." ;;
quita)
	systemctl disable -q --now libilos-rastreo.service; rm -f $U $P; systemctl daemon-reload; echo "QUITADO." ;;
vigila)
	T=/sys/kernel/tracing; C=/sys/kernel/debug/dri/0/clients
	i=0; while [ ! -e /dev/dri/card0 ] && [ $i -lt 25 ]; do sleep 0.2; i=$((i+1)); done
	rm -rf $S; mkdir -m 755 $S
	echo 0 > $T/tracing_on; : > $T/set_ftrace_filter
	for f in drm_dropmaster_ioctl drm_setmaster_ioctl drm_drop_master drm_set_master drm_new_set_master drm_master_release drm_master_open drm_release drm_mode_create_lease_ioctl drm_mode_revoke_lease_ioctl change_console set_console vt_waitactive; do
		echo $f >> $T/set_ftrace_filter 2>/dev/null || echo "sin $f" >> $S/notas.txt
	done
	# Sin filtro, la traza de todo el núcleo frenaría el arranque.
	if grep -q '^drm_' $T/set_ftrace_filter; then echo mono > $T/trace_clock; echo function > $T/current_tracer; echo 1 > $T/options/func_stack_trace; echo 1 > $T/tracing_on; fi
	systemd-notify --ready
	fin() { echo 0 > $T/tracing_on; cat $T/trace > $S/traza.txt; echo 0 > $T/options/func_stack_trace; echo nop > $T/current_tracer; : > $T/set_ftrace_filter; journalctl -b -o short-monotonic --no-pager | grep -v hexagonrpcd > $S/registro.txt; chmod -R a+rX $S; }
	n=0; malas=0
	while [ $n -lt 180 ]; do
		c=$(cat $C 2>/dev/null)
		if echo "$c" | grep -qE '^ *phoc +[0-9]+ +0 ' && ! echo "$c" | grep -qE ' +[0-9]+ +0 +y '; then malas=$((malas+1)); else malas=0; fi
		if [ $malas -ge 2 ]; then
			cut -d' ' -f1 /proc/uptime > $S/perdida.txt; echo "$c" >> $S/perdida.txt; ps -eo pid,ppid,user,etimes,args > $S/procesos.txt; fin
			systemctl restart libilos-sesion.service; exit 0
		fi
		n=$((n+1)); sleep 1
	done
	fin ;;
*) echo "Uso: rastreo.sh pone | quita"; exit 1 ;;
esac
