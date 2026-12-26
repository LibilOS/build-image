#!/bin/bash
# LibilOS completo en una ventana, sin teléfono. En la máquina virtual:
#   ventana.sh prepara   instala el sistema desde salida/repo en una raíz aparte
#   ventana.sh abre      lo arranca con systemd; se ve en http://localhost:6080
#   ventana.sh nueva     borra los datos de prueba (también un PIN olvidado)
#   ventana.sh cierra    lo apaga       ventana.sh dentro ORDEN...  ejecuta algo adentro
set -euo pipefail
L=$(cd "$(dirname "$0")/../.." && pwd); V=$HOME/ventana; R=$V/raiz; N=libilos-ventana; S=$V/zocalo
monta() { mkdir -p "$V"/{arriba,trabajo,raiz,zocalo}; mountpoint -q "$R" || sudo mount -t overlay overlay -o lowerdir="$HOME/raiz",upperdir="$V/arriba",workdir="$V/trabajo" "$R"; }
case ${1:-abre} in
prepara)
	monta; for d in proc sys dev; do sudo mount --bind /$d "$R/$d"; done; trap 'for d in dev sys proc; do sudo umount "$R/$d"; done' EXIT
	sudo rm -rf "$R/opt/repo"; sudo cp -r "$L/salida/repo" "$R/opt/repo"; sudo cp -L --remove-destination /etc/resolv.conf "$R/etc/resolv.conf"
	echo 'deb [trusted=yes] file:/opt/repo ./' | sudo tee "$R/etc/apt/sources.list.d/libilos-local.list" >/dev/null
	printf '#!/bin/sh\nexit 101\n' | sudo tee "$R/usr/sbin/policy-rc.d" >/dev/null; sudo chmod 755 "$R/usr/sbin/policy-rc.d"
	sudo chroot "$R" env DEBIAN_FRONTEND=noninteractive LANG=C sh -c "apt-get update -q | tail -1; apt-get install -y -q --reinstall -o Dpkg::Options::=--force-confnew \$(sed -n 's/^Package: //p' /opt/repo/Packages | grep -vE '^linux|modulos|dkms') wayvnc python3 2>&1 | tail -4; dpkg -C; dpkg-query -W 'libilos-*' | wc -l"
	# Misma versión, misma fecha: Qt creería que la interfaz no cambió.
	sudo find "$R/home" -maxdepth 6 -type d -name qmlcache -prune -exec rm -rf {} +
	# Aquí no hay asiento físico, así que «usar el teléfono en persona» nunca se cumple: la misma regla, sin esa condición.
	sudo sed 's/!subject.local || !subject.active || //; s/if (/if (/; s/"org.freedesktop.ModemManager1.Device.Control"/&, "org.libilos.paquetes.instalar", "org.libilos.paquetes.actualizar"/' "$R/usr/share/polkit-1/rules.d/50-libilos.rules" | sudo tee "$R/etc/polkit-1/rules.d/40-ventana.rules" >/dev/null
	sudo rm -f "$R/usr/sbin/policy-rc.d"; sudo mkdir -p "$R/etc/systemd/system/libilos-sesion.service.d"
	# Sin panel ni botones: pantalla virtual con el tamaño del teléfono y mando por red.
	printf '[Unit]\nConditionPathExists=\nOnFailure=\n[Service]\nTTYPath=\nStandardInput=null\nTTYReset=no\nTTYVHangup=no\nEnvironment=LIBILOS_VENTANA=1 WLR_BACKENDS=headless WLR_LIBINPUT_NO_DEVICES=1 WLR_RENDERER=pixman LIBGL_ALWAYS_SOFTWARE=1 GSK_RENDERER=cairo\nExecStart=\nExecStart=/usr/bin/libilos-compositor -C /etc/libilos/ventana.ini -E /usr/lib/libilos/ventana-sesion\n' | sudo tee "$R/etc/systemd/system/libilos-sesion.service.d/ventana.conf" >/dev/null
	printf '[core]\nxwayland=false\n[output:HEADLESS-1]\nmode = 1080x2400\nscale = 2.75\n' | sudo tee "$R/etc/libilos/ventana.ini" >/dev/null
	printf '#!/bin/sh\n(umask 0; sleep 1.5; exec wayvnc -u /zocalo/vnc) &\nexec /usr/lib/libilos/sesion\n' | sudo tee "$R/usr/lib/libilos/ventana-sesion" >/dev/null; sudo chmod 755 "$R/usr/lib/libilos/ventana-sesion"; sudo mkdir -p "$R/zocalo" ;;
abre)
	monta; sudo machinectl show $N >/dev/null 2>&1 && { echo "Ya está abierta"; exit 0; }; sudo rm -f "$S/vnc"; sudo chmod 777 "$S"
	sudo systemd-run --unit=$N --collect -p Delegate=yes systemd-nspawn --quiet --keep-unit --boot --machine=$N --directory="$R" --network-veth --bind="$S:/zocalo" --capability=CAP_NET_ADMIN >/dev/null
	pgrep -f 'websockify.*6080' >/dev/null || (setsid nohup websockify --web /usr/share/novnc --unix-target="$S/vnc" 127.0.0.1:6080 >/tmp/ventana-web.log 2>&1 </dev/null &)
	for i in $(seq 40); do [ -S "$S/vnc" ] && break; sleep 1; done; sudo chmod 666 "$S/vnc" 2>/dev/null || { echo "No apareció la pantalla"; exit 1; }
	# El contenedor tapa partes de /proc y el kernel impide así que el Navegador aísle sus páginas (bwrap).
	# Basta con que exista un /proc completo; queda en una carpeta que solo abre root.
	sudo systemd-run --quiet --wait --pipe --machine=$N -- sh -c 'mkdir -p -m 700 /run/proc-entero/p && chmod 700 /run/proc-entero && mount -t proc -o nosuid,nodev,noexec proc /run/proc-entero/p' || echo "Aviso: el Navegador no podrá abrir páginas"
	echo "LISTA: http://localhost:6080/vnc.html?autoconnect=1&resize=scale" ;;
nueva)
	# Como recién comprado: borra solo los datos de la ventana (PIN, cuentas, archivos de prueba).
	sudo machinectl show $N >/dev/null 2>&1 && { echo "Primero: ventana.sh cierra"; exit 1; }
	monta; sudo find "$R/home/libil" -mindepth 1 -delete; sudo cp -rT "$R/etc/skel" "$R/home/libil"; sudo chown -R 10000:10000 "$R/home/libil"
	sudo rm -rf "$R"/var/lib/private/libilos-clave "$R"/var/lib/libilos-clave; echo "Lista para empezar de cero" ;;
cierra) sudo machinectl poweroff $N || true; for i in $(seq 20); do sudo machinectl show $N >/dev/null 2>&1 || break; sleep 1; done ;;
dentro) shift; sudo systemd-run --quiet --wait --pipe --machine=$N -- "$@" ;;
esac
