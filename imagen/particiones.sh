#!/bin/bash
# En la máquina virtual: convierte la raíz de construir.sh en las dos imágenes que se escriben por fastboot.
# Uso: particiones.sh CARPETA-DE-SALIDA
set -euo pipefail; D=${1:?Indica la carpeta de salida}; T=${TRABAJO:-$HOME/imagen}; R=$T/raiz; G=${GESTOR:?Falta BOOTAA64.EFI de systemd-boot}
K=$(ls "$R/usr/lib/modules"); U=$(cat /proc/sys/kernel/random/uuid); ESP=1E17-BB2F; mkdir -p "$D"
# La partición crece sola hasta ocupar todo en el primer encendido (x-systemd.growfs).
printf 'UUID=%s / ext4 defaults,noatime,x-systemd.growfs 0 1\nUUID=%s /boot/arranque vfat noauto,umask=0077 0 0\n' $U $ESP | sudo tee "$R/etc/fstab" >/dev/null; sudo mkdir -p "$R/boot/arranque"
M=$(( ($(sudo du -xsm "$R" | cut -f1) * 13 / 10 + 512) / 4 * 4 )); rm -f "$T/sistema.img"
sudo mkfs.ext4 -q -b 4096 -L libilos -U $U -J size=128 -d "$R" "$T/sistema.img" ${M}M; sudo chown "$(id -u):$(id -g)" "$T/sistema.img"
/usr/sbin/e2fsck -fn "$T/sistema.img" >/dev/null 2>&1 || { echo "La imagen del sistema tiene errores"; exit 1; }
A=$T/arranque.img; rm -f "$A"; truncate -s 320M "$A"; /usr/sbin/mkfs.vfat -F 32 -S 4096 -s 1 -i ${ESP/-/} -n LIBILOS "$A" >/dev/null
E=$T/esp; rm -rf "$E"; mkdir -p "$E"/{EFI/BOOT,loader/entries,libilos73}
cp "$G" "$E/EFI/BOOT/BOOTAA64.EFI"; cp "$R/usr/lib/modules/$K/vmlinuz" "$R/usr/lib/modules/$K/joyeuse.dtb" "$E/libilos73/"; sudo cat "$R/boot/initrd.img-$K" > "$E/libilos73/initrd"
printf 'timeout 3\ndefault libilos.conf\n' > "$E/loader/loader.conf"
entrada() { printf 'title %s\nsort-key %s\nlinux /libilos73/vmlinuz\ninitrd /libilos73/initrd\ndevicetree /libilos73/joyeuse.dtb\noptions boot=libilos libilos.disco=UUID=%s console=tty0 loglevel=6 panic=20%s\n' "$2" "$3" $U "$4" > "$E/loader/entries/$1.conf"; }
entrada libilos "LibilOS" a-libilos ""; entrada libilos-sin-interfaz "LibilOS sin interfaz (reparar por USB)" z-libilos " systemd.unit=multi-user.target"
MTOOLS_SKIP_CHECK=1 mcopy -s -i "$A" "$E"/* ::/; /usr/sbin/fsck.vfat -n "$A" >/dev/null || { echo "La imagen de arranque tiene errores"; exit 1; }
cp "$A" "$D/arranque.img"; img2simg "$T/sistema.img" "$D/sistema.img" 4096; cp "$R/usr/share/libilos-imagen.txt" "$D/contenido.txt"
(cd "$D"; sha256sum arranque.img sistema.img contenido.txt > SHA256SUMS; ls -lh; cat SHA256SUMS); echo IMAGENES-LISTAS
