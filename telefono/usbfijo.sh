#!/bin/sh
# Dentro de LibilOS. pone: arranca con el kernel que no pierde los avisos del cable USB. quita: vuelve al kernel de antes.
# El kernel de antes no se toca: lo sigue usando la opción «LibilOS sin interfaz» del menú de arranque.
set -eu; cd "$(dirname "$0")"
case "${1:-}" in pone | quita) ;; *) echo "Uso: $0 pone|quita"; exit 1 ;; esac
[ "$(id -u)" = 0 ] || { echo "Ejecútalo con sudo"; exit 1; }
sha256sum -c --quiet SHA256SUMS || { echo "Archivos dañados: no cambio nada"; exit 1; }
[ "$(uname -r)" = 7.3.11-libilos ] || [ -n "${DISCO:-}" ] || { echo "Kernel inesperado: no cambio nada"; exit 1; }
M=$(mktemp -d); mount "${DISCO:-/dev/disk/by-uuid/1E17-BB2F}" "$M"; trap 'umount "$M"; rmdir "$M"' EXIT
C=$M/loader/entries/libilos.conf; R=$M/loader/entries/libilos-sin-interfaz.conf; V=/libilos73/vmlinuz; N=/libilos73/usb/vmlinuz
[ -f "$C" ] && grep -q "^linux $V\$" "$R" && grep -q "^linux \($V\|$N\)\$" "$C" && echo "85cb3355031dc2e7ef8a6a193849cece0972f047bac7c9db96cd415c7e3d22ca  $M$V" | sha256sum -c --quiet || { echo "El arranque no es el esperado: no cambio nada"; exit 1; }
antes=$(sha256sum "$M/loader/loader.conf" "$R" "$M$V" "$M/libilos73/initrd" "$M/libilos73/joyeuse.dtb")
if [ "$1" = pone ]; then
	T=$N; [ "$(df -Pk "$M" | awk 'NR==2{print $4}')" -gt 40000 ] || { echo "No hay espacio: no cambio nada"; exit 1; }
	mkdir -p "$M/libilos73/usb"; cp vmlinuz "$M$N.nuevo"; sync; cmp vmlinuz "$M$N.nuevo"; mv "$M$N.nuevo" "$M$N"; sync
else T=$V; fi
sed "s|^linux .*|linux $T|" "$C" > "$C.nuevo"
[ "$(grep -c "^linux $T\$" "$C.nuevo")" = 1 ] && [ "$(grep -v '^linux ' "$C")" = "$(grep -v '^linux ' "$C.nuevo")" ] || { rm -f "$C.nuevo"; echo "La opción quedó mal: no la cambio"; exit 1; }
sync; mv "$C.nuevo" "$C"; sync
[ "$1" = pone ] || rm -rf "$M/libilos73/usb"; sync
[ "$antes" = "$(sha256sum "$M/loader/loader.conf" "$R" "$M$V" "$M/libilos73/initrd" "$M/libilos73/joyeuse.dtb")" ] || { echo "ATENCIÓN: cambió algo más. Avísame antes de reiniciar."; exit 1; }
grep '^linux' "$C"; echo "LISTO: $1. Reinicia el teléfono para que se note."
