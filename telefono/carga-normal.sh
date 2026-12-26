#!/bin/sh
# Dentro de LibilOS: hace que la opción normal del menú use la descripción de equipo que permite cargar.
# Solo cambia la línea devicetree de libilos.conf. No toca el predeterminado ni la opción de postmarketOS.
# Uso: carga-normal.sh pone|quita
set -eu
[ "$(id -u)" = 0 ] || { echo "Ejecútalo con sudo"; exit 1; }
A=0938b004646274e16d71a6b8251d0446fe2c30b3bf16b56cd1a622c24093758a
B=801ec1506214f8d0da55a81971c8ccdf64744d3476bc7c422d29b2f3628a35b4
M=$(mktemp -d); mount "${DISCO:-/dev/disk/by-uuid/1E17-BB2F}" "$M"; trap 'umount "$M"; rmdir "$M"' EXIT
E=$M/loader/entries; C=$E/libilos.conf; N=/libilos73/carga/joyeuse.dtb; V=/libilos73/joyeuse.dtb
suma() { [ "$(sha256sum "$M$1" 2>/dev/null | cut -d' ' -f1)" = "$2" ] || { echo "$1 no es el esperado: no cambio nada"; exit 1; }; }
apunta() { # $1 origen, $2 destino, $3 conf, $4 título, $5 orden
	sed -e "s|^devicetree .*|devicetree $2|" -e "s|^title .*|title $4|" -e "s|^sort-key .*|sort-key $5|" "$1" > "$3.nuevo"
	[ "$(grep -c "^devicetree $2\$" "$3.nuevo")" = 1 ] && grep -q '^linux /libilos73/vmlinuz$' "$3.nuevo" && grep -q '^initrd /libilos73/initrd$' "$3.nuevo" && grep -q '^options boot=libilos ' "$3.nuevo" || { rm -f "$3.nuevo"; echo "La opción quedó mal: no cambio nada"; exit 1; }
	sync; mv "$3.nuevo" "$3"; sync
}
[ -f "$C" ] && [ -f "$E/pmos.conf" ] || { echo "No encuentro el arranque: no cambio nada"; exit 1; }
antes=$(sha256sum "$M/loader/loader.conf" "$E/pmos.conf")
T="LibilOS (Debian 13, Linux 7.3)"
case "${1:-}" in
pone)
	suma $N $A; suma $V $B
	apunta "$C" $V "$E/libilos-sin-carga.conf" "LibilOS (anterior, sin carga)" zz-libilos-sin-carga
	apunta "$C" $N "$C" "$T" zz-libilos ;;
quita)
	suma $V $B
	apunta "$C" $V "$C" "$T" zz-libilos ;;
*) echo "Uso: $0 pone|quita"; exit 1 ;;
esac
[ "$antes" = "$(sha256sum "$M/loader/loader.conf" "$E/pmos.conf")" ] || { echo "ATENCIÓN: cambió algo más"; exit 1; }
grep -H -E '^(title|devicetree)' "$E"/*.conf | sed "s|$E/||"; grep '^default' "$M/loader/loader.conf"
echo "LISTO: $1"
