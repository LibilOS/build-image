#!/bin/sh
# Dentro de LibilOS. prueba: pregunta al chip NFC si está ahí, sin instalar nada. pone: añade su controlador y la descripción
# del equipo con el NFC; se activa al reiniciar. quita: vuelve a la anterior. lee: busca etiquetas durante un minuto.
# No toca el arranque predeterminado ni las demás opciones. Uso: nfc.sh pone|quita|lee|prueba
set -eu; cd "$(dirname "$0")"
[ "$(id -u)" = 0 ] || { echo "Ejecútalo con sudo"; exit 1; }
sha256sum -c --quiet SHA256SUMS || { echo "Archivos dañados: no hago nada"; exit 1; }
L=7.3.11-libilos; [ "$(uname -r)" = $L ] || { echo "Este no es el kernel esperado"; exit 1; }
prueba() {
	[ ! -d /sys/class/nfc/nfc0 ] || { echo "El NFC ya está en uso: usa lee"; exit 1; }
	R=$PWD/registro; : > "$R"
	for p in 1 2; do
		echo "EMPIEZA paso $p" >> "$R"; sync
		antes=$(dmesg | grep -c nfc-prueba || true)
		insmod ./nfc_prueba.ko paso=$p 2>/dev/null || true
		dmesg | grep nfc-prueba | tail -n +$((antes + 1)) | sed 's/.*nfc-prueba: //' >> "$R"; sync
		grep -q "paso $p terminado" "$R" || { echo "El paso $p no terminó" | tee -a "$R"; break; }
	done
	chmod 644 "$R"; cat "$R"
	if grep -q CONTESTA "$R"; then echo "LISTO: el chip NFC contesta."; else echo "LISTO: el chip NFC no contestó."; fi
}
case "${1:-}" in
prueba) prueba; exit 0 ;;
lee) python3 lee-nfc.py 2>&1 | tee lectura; dmesg | grep -iE "nfc|nxp|nci" | grep -v nfc-prueba | tail -15 > avisos; chmod 644 lectura avisos; exit 0 ;;
pone | quita) ;;
*) echo "Uso: $0 pone|quita|lee|prueba"; exit 1 ;;
esac
R=${RAIZ:-}; K=$R/lib/modules/$L/kernel/drivers/nfc/nxp-nci
M=$(mktemp -d); mount "${DISCO:-/dev/disk/by-uuid/1E17-BB2F}" "$M"; trap 'umount "$M"; rmdir "$M"' EXIT
C=$M/loader/entries/libilos.conf; V=/libilos73/medidor/joyeuse.dtb; N=/libilos73/nfc/joyeuse.dtb
[ -f "$C" ] && [ -f "$M/loader/entries/pmos.conf" ] && cmp -s "$M$V" antes.dtb || { echo "El arranque no es el esperado: no cambio nada"; exit 1; }
grep -q "^devicetree \($V\|$N\)\$" "$C" || { echo "Otra descripción en uso: no cambio nada"; grep ^devicetree "$C"; exit 1; }
antes=$(sha256sum "$M/loader/loader.conf" "$M"/loader/entries/pmos.conf)
pon() { cp "$1" "$2.nuevo"; cmp "$1" "$2.nuevo"; sync; mv "$2.nuevo" "$2"; sync; }
apunta() {
	sed "s|^devicetree .*|devicetree $1|" "$C" > "$C.nuevo"
	[ "$(grep -c "^devicetree $1\$" "$C.nuevo")" = 1 ] && grep -q '^linux /libilos73/vmlinuz$' "$C.nuevo" && grep -q '^options boot=libilos ' "$C.nuevo" || { rm -f "$C.nuevo"; echo "La opción quedó mal: no la cambio"; exit 1; }
	sync; mv "$C.nuevo" "$C"; sync
}
if [ "$1" = pone ]; then
	mkdir -p "$K" "$M/libilos73/nfc"; pon nxp-nci.ko.zst "$K/nxp-nci.ko.zst"; pon nxp-nci_i2c.ko.zst "$K/nxp-nci_i2c.ko.zst"
	pon joyeuse.dtb "$M$N"; apunta $N
else
	apunta $V; rm -f "$K/nxp-nci.ko.zst" "$K/nxp-nci_i2c.ko.zst"
fi
depmod ${R:+-b "$R"} $L
[ "$antes" = "$(sha256sum "$M/loader/loader.conf" "$M"/loader/entries/pmos.conf)" ] || { echo "ATENCIÓN: cambió algo más"; exit 1; }
grep ^devicetree "$C"; echo "LISTO: $1. Reinicia para activarlo."
