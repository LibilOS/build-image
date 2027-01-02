#!/bin/bash
# Desde la Mac: LibilOS en la partición super y tus datos, cifrados, en userdata.
#
#   instalar-super.sh respalda    con LibilOS encendido: copia a la Mac el Android de super y tus archivos. Solo lee.
#   instalar-super.sh             en fastboot: revisa todo y no escribe nada.
#   instalar-super.sh nueva       en fastboot: instala desde cero. BORRA todo.
#   instalar-super.sh actualiza   en fastboot: cambia el sistema y CONSERVA tus datos. Solo si ya se instaló con «nueva».
#   instalar-super.sh devuelve    con LibilOS recién instalado: regresa tus archivos.
#
# Solo escribe cache, super y userdata. No toca boot (ya tiene U-Boot), recovery, el módem ni persist.
set -euo pipefail; cd "$(dirname "$0")"; umask 077
F=${FASTBOOT:-fastboot}; G=${RESPALDO:-$HOME/LibilOS-respaldo}; C=${1:-revisa}
L=${LLAVE:-$HOME/LibilOS-trabajo/llave-banco}; EN=(${SSH_EXTRA:-}); D=${TELEFONO:-172.16.42.1}
alto() { echo "ALTO: $*"; exit 1; }
entra() { ssh ${EN[@]+"${EN[@]}"} -i "$L" -o IdentitiesOnly=yes -o ConnectTimeout=5 -o LogLevel=ERROR -o StrictHostKeyChecking=accept-new -o UserKnownHostsFile="${CONOCIDOS:-$HOME/LibilOS-trabajo/base/known_hosts${K:-}}" "$@"; }
suma() { shasum -a 256 "$1" | cut -d' ' -f1; }

respalda() {
	entra "libil@$D" true || alto "no veo el teléfono por USB"
	mkdir -p "$G"; [ ! -e "$G/archivos.tar.gz" ] || alto "ya hay un respaldo en $G. Muévelo o cámbiale el nombre antes de hacer otro."
	libres=$(df -k "$G" | awk 'END{print int($4/1048576)}')
	usa=$(entra "libil@$D" "du -sm --exclude=.cache /home/libil 2>/dev/null | cut -f1"); [ "$libres" -gt $((usa / 1024 + 9)) ] || alto "la Mac tiene $libres GB libres; hacen falta $((usa / 1024 + 10))"
	echo "1/2 Tus archivos: fotos, mensajes, contactos, notas y ajustes ($usa MB)"
	# La suma se calcula en el teléfono mientras se envía: comprueba lo que salió, no lo que llegó.
	entra "libil@$D" 'bash -c "cd /home/libil; tar -cz --exclude=./.cache --exclude=./super.zst --warning=no-file-changed . | tee >(sha256sum | cut -c1-64 > /tmp/suma-archivos)"' > "$G/archivos.parte"
	[ "$(suma "$G/archivos.parte")" = "$(entra "libil@$D" 'sleep 1; cat /tmp/suma-archivos; rm /tmp/suma-archivos')" ] || alto "la copia de tus archivos llegó mal"
	gzip -t "$G/archivos.parte" || alto "la copia de tus archivos está dañada"
	echo "2/2 El Android que hay en super. Pide tu contraseña de administrador y tarda unos minutos."
	entra -t "libil@$D" 'sudo sh -c "umask 077; dd if=/dev/disk/by-partlabel/super bs=4M status=none | zstd -q -3 -T4 -f -o /home/libil/super.zst && chown libil /home/libil/super.zst"'
	S=$(entra "libil@$D" 'sha256sum < super.zst | cut -c1-64'); entra "libil@$D" 'cat super.zst' > "$G/super.parte"
	[ "$(suma "$G/super.parte")" = "$S" ] || alto "la copia de super llegó mal"
	entra "libil@$D" 'rm super.zst'; mv "$G/super.parte" "$G/super.img.zst"; mv "$G/archivos.parte" "$G/archivos.tar.gz"
	(cd "$G" && shasum -a 256 archivos.tar.gz super.img.zst > SHA256SUMS); ls -lh "$G"
	echo "RESPALDO VERIFICADO en $G. Lleva tus datos sin cifrar: no lo compartas."
}
devuelve() {
	K=.super; [ -f "$G/archivos.tar.gz" ] || alto "no hay respaldo en $G"
	(cd "$G" && shasum -a 256 -c SHA256SUMS >/dev/null) || alto "el respaldo está dañado"
	entra "libil@$D" '! [ -e /run/libilos-cifrado/cerrado ]' || alto "no veo el teléfono, o falta desbloquearlo"
	echo "Regresando tus archivos"; entra "libil@$D" 'tar -xzf - -C /home/libil --exclude=./.ssh && sync' < "$G/archivos.tar.gz"
	echo "LISTO. Reinicia el teléfono para que todo los vuelva a leer."
}
revisa() {
	command -v "$F" >/dev/null || alto "falta fastboot en la Mac"
	echo "1/3 Revisando los archivos"; shasum -a 256 -c SHA256SUMS >/dev/null || alto "los archivos están dañados"
	echo "2/3 Revisando el teléfono"
	N=$("$F" devices | grep -c 'fastboot$' || true)
	[ "$N" = 1 ] || alto "veo $N teléfonos en fastboot. Apágalo y enciéndelo con Volumen abajo + Encendido."
	dato() { "$F" getvar "$1" 2>&1 | tr -d '\r' | sed -n "s/^$1: *//p" | head -1; }
	[ "$(dato product)" = joyeuse ] || alto "no es un Redmi Note 9 Pro (joyeuse)"
	[ "$(dato unlocked)" = yes ] || alto "el bootloader no figura como desbloqueado"
	cabe() { local t; t=$(dato "partition-size:$1"); t=${t#0x}; [[ "$t" =~ ^[0-9A-Fa-f]+$ ]] || alto "no puedo leer el tamaño de $1"; [ $((16#$t)) -ge "$2" ] || alto "$1 es más pequeña de lo esperado"; }
	cabe cache 335544320; cabe super 8500000000; cabe userdata 32000000000
	B=$(dato battery-soc-ok); [ "$B" = yes ] || alto "batería baja o sin dato (${B:-nada})"
	echo "    Redmi Note 9 Pro, desbloqueado y con batería"
}
pregunta() { printf 'Escribe %s para continuar: ' "$1"; read -r R; [ "$R" = "$1" ] || { echo "Cancelado. No escribí nada."; exit 1; }; }
# Cada instalación del sistema crea su propia identidad SSH.
sistema() { rm -f "$HOME/LibilOS-trabajo/base/known_hosts.super"; "$F" flash cache arranque.img; "$F" -S 512M flash super sistema.img; }

case "$C" in
respalda | devuelve) "$C" ;;
revisa) revisa; echo "Todo bien. No escribí nada. Para instalar: $0 nueva" ;;
nueva)
	revisa
	if [ -f "$G/super.img.zst" ]; then (cd "$G" && shasum -a 256 -c SHA256SUMS >/dev/null) || alto "el respaldo de $G está dañado"; echo "    Hay un respaldo verificado en $G"
	else echo; echo "NO hay respaldo del Android de super ni de tus archivos."; pregunta "SIN RESPALDO"; fi
	echo; echo "Se BORRARÁ todo: el LibilOS actual, el Android de super, fotos, mensajes, contactos y ajustes. No se puede deshacer."; pregunta BORRAR
	echo "3/3 Escribiendo; no desconectes el cable"
	# La marca va primero: si algo se corta, el sistema viejo no arranca a medias con datos nuevos.
	"$F" flash userdata datos.img; sistema
	echo "INSTALADO. Reiniciando."; "$F" reboot
	echo "En el primer encendido cifra la partición de datos; puede tardar un poco más." ;;
actualiza)
	revisa; echo; echo "Se cambiará el sistema. Tus archivos, ajustes y PIN se conservan."; pregunta ACTUALIZAR
	echo "3/3 Escribiendo; no desconectes el cable"; sistema
	echo "ACTUALIZADO. Reiniciando."; "$F" reboot ;;
*) sed -n '2,9p' "$0" | cut -c3-; exit 1 ;;
esac
