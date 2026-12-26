#!/bin/sh
# Dentro de LibilOS: instala el medidor de batería nuevo (módulo qcom_qg y resistencia corregida) o vuelve al anterior.
# Se activa al reiniciar. No toca el arranque predeterminado ni las demás opciones. Uso: medidor.sh pone|anterior|quita
# anterior: la primera versión de este medidor; quita: el módulo original de LibilOS
set -eu; cd "$(dirname "$0")"
[ "$(id -u)" = 0 ] || { echo "Ejecútalo con sudo"; exit 1; }
sha256sum -c --quiet SHA256SUMS || { echo "Archivos dañados: no cambio nada"; exit 1; }
R=${RAIZ:-}; L=7.3.11-libilos; K=$R/lib/modules/$L/kernel/drivers/power/supply/qcom_qg.ko.zst
[ -s "$K" ] || { echo "No encuentro el módulo: no cambio nada"; exit 1; }
M=$(mktemp -d); mount "${DISCO:-/dev/disk/by-uuid/1E17-BB2F}" "$M"; trap 'umount "$M"; rmdir "$M"' EXIT
C=$M/loader/entries/libilos.conf; N=/libilos73/medidor/joyeuse.dtb; V=/libilos73/carga/joyeuse.dtb
[ -f "$C" ] && [ -f "$M/loader/entries/pmos.conf" ] && [ -s "$M$V" ] || { echo "No encuentro el arranque: no cambio nada"; exit 1; }
antes=$(sha256sum "$M/loader/loader.conf" "$M"/loader/entries/pmos.conf)
pon() { cp "$1" "$2.nuevo"; cmp "$1" "$2.nuevo"; sync; mv "$2.nuevo" "$2"; sync; }
apunta() {
	sed "s|^devicetree .*|devicetree $1|" "$C" > "$C.nuevo"
	[ "$(grep -c "^devicetree $1\$" "$C.nuevo")" = 1 ] && grep -q '^linux /libilos73/vmlinuz$' "$C.nuevo" && grep -q '^options boot=libilos ' "$C.nuevo" || { rm -f "$C.nuevo"; echo "La opción quedó mal: no la cambio"; exit 1; }
	sync; mv "$C.nuevo" "$C"; sync
}
case "${1:-}" in
pone)
	grep -q "^devicetree \($V\|$N\)\$" "$C" || { echo "Falta antes: carga-normal.sh pone"; exit 1; }
	cmp -s "$K" antes.ko.zst || cmp -s "$K" previo.ko.zst || cmp -s "$K" qcom_qg.ko.zst || { echo "El módulo instalado no es el esperado: no cambio nada"; exit 1; }
	mkdir -p "$M/libilos73/medidor"; pon joyeuse.dtb "$M$N"
	pon qcom_qg.ko.zst "$K"; apunta $N ;;
anterior)
	grep -q "^devicetree $N\$" "$C" && cmp -s "$M$N" joyeuse.dtb || { echo "El medidor no está puesto: no cambio nada"; exit 1; }
	pon previo.ko.zst "$K" ;;
quita)
	apunta $V; pon antes.ko.zst "$K" ;;
*) echo "Uso: $0 pone|anterior|quita"; exit 1 ;;
esac
depmod ${R:+-b "$R"} $L
[ "$antes" = "$(sha256sum "$M/loader/loader.conf" "$M"/loader/entries/pmos.conf)" ] || { echo "ATENCIÓN: cambió algo más"; exit 1; }
sha256sum "$K" | cut -c1-12; grep ^devicetree "$C"; grep '^default' "$M/loader/loader.conf"
echo "LISTO: $1. Reinicia para activarlo."
