#!/bin/sh
# Dentro de LibilOS. pone: instala la captura de cámara (módulo qcom-camss y descripción del equipo con sus buses); se activa al reiniciar.
# quita: vuelve al módulo y a la descripción anteriores. comprueba: captura unos cuadros con cada cámara y mide; no guarda fotos ni pide clave.
# No toca el arranque predeterminado ni las demás opciones. Uso: captura.sh pone|quita|comprueba
set -eu; cd "$(dirname "$0")"
sha256sum -c --quiet SHA256SUMS || { echo "Archivos dañados: no hago nada"; exit 1; }
if [ "${1:-}" = comprueba ]; then
	grep -q '^qcom_camss ' /proc/modules || { echo "La captura no está activa. ¿Reiniciaste después de ponerla?"; exit 1; }
	n=$(dmesg | grep -c 'status stuck at' || true); bien=0
	for c in "frontal ov16a1q msm_csiphy3" "macro s5k5e9 msm_csiphy2"; do
		set -- $c; echo "== $1"
		if timeout -k 3 30 ./fotocam "$2" "$3" > medida-$1 2>&1; then bien=$((bien + 1)); fi
		tail -2 medida-$1
	done
	echo "avisos de reloj nuevos: $(($(dmesg | grep -c 'status stuck at' || true) - n))"
	echo "LISTO: $bien de 2 cámaras capturan."; exit 0
fi
[ "$(id -u)" = 0 ] || { echo "Ejecútalo con sudo"; exit 1; }
R=${RAIZ:-}; L=7.3.11-libilos; K=$R/lib/modules/$L/kernel/drivers/media/platform/qcom/camss/qcom-camss.ko.zst; G=$R/var/lib/libilos-captura
case "${1:-}" in pone | quita) ;; *) echo "Uso: $0 pone|quita|comprueba"; exit 1 ;; esac
[ -s "$K" ] || { echo "No encuentro el módulo: no cambio nada"; exit 1; }
M=$(mktemp -d); mount "${DISCO:-/dev/disk/by-uuid/1E17-BB2F}" "$M"; trap 'umount "$M"; rmdir "$M"' EXIT
C=$M/loader/entries/libilos.conf; V=/libilos73/nfc/joyeuse.dtb; N=/libilos73/captura/joyeuse.dtb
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
	if [ ! -s "$G/antes.ko.zst" ]; then
		# Solo guarda como original un módulo de este kernel que aún no conozca este equipo.
		[ "$(modinfo -F vermagic "$K" | cut -d' ' -f1)" = $L ] && ! modinfo -F alias "$K" | grep -q sc7180 || { echo "El módulo instalado no es el esperado: no cambio nada"; exit 1; }
		mkdir -p "$G"; pon "$K" "$G/antes.ko.zst"
	fi
	mkdir -p "$M/libilos73/captura"; pon joyeuse.dtb "$M$N"; pon qcom-camss.ko.zst "$K"; apunta $N
else
	[ -s "$G/antes.ko.zst" ] || { echo "No está puesta: no cambio nada"; exit 1; }
	apunta $V; pon "$G/antes.ko.zst" "$K"
fi
depmod ${R:+-b "$R"} $L; sync
[ "$antes" = "$(sha256sum "$M/loader/loader.conf" "$M"/loader/entries/pmos.conf)" ] || { echo "ATENCIÓN: cambió algo más"; exit 1; }
grep ^devicetree "$C"; echo "LISTO: $1. Reinicia para activarlo."
