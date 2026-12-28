#!/bin/bash
# Desde la Mac, con el teléfono en modo fastboot: instala LibilOS desde cero. BORRA todo lo que hay en el teléfono (LibilOS, Nura y sus datos).
# Solo escribe cache y userdata. No toca boot (ya tiene U-Boot), recovery, super, el módem ni persist.
# Uso: instalar-limpio.sh           revisa todo y no escribe nada
#      instalar-limpio.sh instala   pide confirmación y escribe
set -euo pipefail; cd "$(dirname "$0")"
F=${FASTBOOT:-fastboot}; command -v "$F" >/dev/null || { echo "Falta fastboot en la Mac"; exit 1; }
case "${1:-}" in "" | instala) ;; *) echo "Uso: $0 [instala]"; exit 1 ;; esac
echo "1/3 Revisando los archivos"
shasum -a 256 -c SHA256SUMS >/dev/null || { echo "ALTO: los archivos están dañados"; exit 1; }
echo "2/3 Revisando el teléfono"
N=$("$F" devices | grep -c 'fastboot$' || true)
[ "$N" = 1 ] || { echo "ALTO: veo $N teléfonos en fastboot. Apágalo y enciéndelo con Volumen abajo + Encendido."; exit 1; }
dato() { "$F" getvar "$1" 2>&1 | tr -d '\r' | sed -n "s/^$1: *//p" | head -1; }
[ "$(dato product)" = joyeuse ] || { echo "ALTO: no es un Redmi Note 9 Pro (joyeuse)"; exit 1; }
[ "$(dato unlocked)" = yes ] || { echo "ALTO: el bootloader no figura como desbloqueado"; exit 1; }
cabe() { local t; t=$(dato "partition-size:$1"); t=${t#0x}; [[ "$t" =~ ^[0-9A-Fa-f]+$ ]] || { echo "ALTO: no puedo leer el tamaño de $1"; exit 1; }; [ $((16#$t)) -ge "$2" ] || { echo "ALTO: $1 es más pequeña de lo esperado"; exit 1; }; }
cabe cache 335544320; cabe userdata 32000000000
B=$(dato battery-soc-ok); [ "$B" = yes ] || { echo "ALTO: batería baja o sin dato (${B:-nada})"; exit 1; }
echo "    Redmi Note 9 Pro, desbloqueado y con batería"
[ "${1:-}" = instala ] || { echo "Todo bien. No escribí nada. Para instalar: $0 instala"; exit 0; }
echo; echo "Se BORRARÁ todo: LibilOS actual, Nura, fotos, mensajes, contactos y ajustes. No se puede deshacer."
printf 'Escribe BORRAR para continuar: '; read -r R; [ "$R" = BORRAR ] || { echo "Cancelado. No escribí nada."; exit 1; }
echo "3/3 Escribiendo; no desconectes el cable"
"$F" flash cache arranque.img
"$F" -S 512M flash userdata sistema.img
echo "INSTALADO. Reiniciando."; "$F" reboot
echo "El primer encendido puede tardar más. Después, para poner la contraseña de administrador: ./primera-clave.sh"
