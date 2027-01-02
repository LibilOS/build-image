#!/bin/bash
# Convierte la raíz de construir.sh en las imágenes del dispositivo activo (DEVICE=vendor/model).
# Uso: DEVICE=xiaomi/miatoll GESTOR=BOOTAA64.EFI particiones.sh CARPETA-DE-SALIDA
# Con DATOS=userdata el sistema va solo en su partición (super) y los datos de la persona, cifrados, en la de ese nombre:
# sale además datos.img, la marca que autoriza al primer encendido a cifrarla.
set -euo pipefail
# shellcheck source=../dispositivo.sh
source "$(dirname "$0")/../dispositivo.sh"
D=${1:?Indica la carpeta de salida}; T=${TRABAJO:-$HOME/imagen}; R=$T/raiz
if [ "$DEVICE_BOOT_TYPE" != "systemd-boot-fastboot" ]; then
	echo "ERROR: Esquema de arranque no soportado aún por particiones.sh: $DEVICE_BOOT_TYPE" >&2
	exit 1
fi
G=${GESTOR:?Falta BOOTAA64.EFI de systemd-boot}
K=$(ls "$R/usr/lib/modules"); U=$(cat /proc/sys/kernel/random/uuid); ESP=1E17-BB2F; mkdir -p "$D"
DTB=${DEVICE_DTB_NAME:-}; BDIR=${DEVICE_BOOT_DIR:-libilos}; BS=${DEVICE_FASTBOOT_BLOCK_SIZE:-4096}
# La partición crece sola hasta ocupar todo en el primer encendido (x-systemd.growfs).
printf 'UUID=%s / ext4 defaults,noatime,x-systemd.growfs 0 1\nUUID=%s /boot/arranque vfat noauto,umask=0077 0 0\n' "$U" "$ESP" | sudo tee "$R/etc/fstab" >/dev/null; sudo mkdir -p "$R/boot/arranque"
M=$(( ($(sudo du -xsm "$R" | cut -f1) * 13 / 10 + 512) / 4 * 4 )); rm -f "$T/sistema.img"
sudo mkfs.ext4 -q -b "$BS" -L libilos -U "$U" -J size=128 -d "$R" "$T/sistema.img" "${M}M"; sudo chown "$(id -u):$(id -g)" "$T/sistema.img"
/usr/sbin/e2fsck -fn "$T/sistema.img" >/dev/null 2>&1 || { echo "La imagen del sistema tiene errores"; exit 1; }
A=$T/arranque.img; rm -f "$A"; truncate -s 320M "$A"; /usr/sbin/mkfs.vfat -F 32 -S "$BS" -s 1 -i "${ESP/-/}" -n LIBILOS "$A" >/dev/null
E=$T/esp; rm -rf "$E"; mkdir -p "$E"/{EFI/BOOT,loader/entries,"$BDIR"}
cp "$G" "$E/EFI/BOOT/BOOTAA64.EFI"; cp "$R/usr/lib/modules/$K/vmlinuz" "$E/$BDIR/"
[ -z "$DTB" ] || cp "$R/usr/lib/modules/$K/$DTB" "$E/$BDIR/"
sudo cat "$R/boot/initrd.img-$K" > "$E/$BDIR/initrd"
printf 'timeout 3\ndefault libilos.conf\n' > "$E/loader/loader.conf"
entrada() {
	{
		printf 'title %s\nsort-key %s\nlinux /%s/vmlinuz\ninitrd /%s/initrd\n' "$2" "$3" "$BDIR" "$BDIR"
		[ -z "$DTB" ] || printf 'devicetree /%s/%s\n' "$BDIR" "$DTB"
		printf 'options %s libilos.disco=UUID=%s%s\n' "$DEVICE_BOOT_CMDLINE" "$U" "${DATOS:+ libilos.datos=PARTLABEL=$DATOS}$4"
	} > "$E/loader/entries/$1.conf"
}
entrada libilos "LibilOS" a-libilos ""; entrada libilos-sin-interfaz "LibilOS sin interfaz (reparar por USB)" z-libilos " systemd.unit=multi-user.target"
MTOOLS_SKIP_CHECK=1 mcopy -s -i "$A" "$E"/* ::/; /usr/sbin/fsck.vfat -n "$A" >/dev/null || { echo "La imagen de arranque tiene errores"; exit 1; }
cp "$A" "$D/arranque.img"; if [ -n "${DATOS:-}" ]; then printf 'LIBILOS-DATOS-NUEVO\n' > "$D/datos.img"; truncate -s 32M "$D/datos.img"; fi # 32 MB: cubre las dos cabeceras de un cifrado anterior y todas sus claves
img2simg "$T/sistema.img" "$D/sistema.img" "$BS"; cp "$R/usr/share/libilos-imagen.txt" "$D/contenido.txt"
(cd "$D"; sha256sum arranque.img sistema.img ${DATOS:+datos.img} contenido.txt > SHA256SUMS; ls -lh; cat SHA256SUMS); [ "$M" -lt "${MAXIMO_MB:-999999}" ] || { echo "El sistema no cabe: $M MB"; exit 1; }; echo IMAGENES-LISTAS
