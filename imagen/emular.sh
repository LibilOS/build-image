#!/bin/bash
# En la máquina virtual: arranca las dos imágenes en QEMU como en el teléfono: UEFI, systemd-boot, un disco de sectores de 4 KiB y la partición más grande que el sistema.
# Prueba el arranque, el crecimiento y los servicios; no prueba nada del equipo real. Uso: emular.sh CARPETA-DE-IMAGENES [SEGUNDOS]
# Con LLAVE=archivo entra por SSH, como por USB, ejecuta REVISA (un guion) y repite tras reiniciar.
# Al terminar deja el disco en $TRABAJO/emu para revisarlo.
set -euo pipefail; I=$(cd "$1" && pwd); S=${2:-240}; T=${TRABAJO:-$HOME/imagen}/emu; UEFI=/usr/share/AAVMF; mkdir -p "$T"; cd "$T"
rm -f disco.img sis.raw; simg2img "$I/sistema.img" sis.raw; cp "$I/arranque.img" arr.raw
# Aquí no vale la descripción del teléfono, y la salida va por el puerto serie
export MTOOLS_SKIP_CHECK=1; mcopy -n -i arr.raw ::/loader/entries/libilos.conf e.conf 2>/dev/null || true
sed -i '/^devicetree/d; s/console=tty0/console=tty0 console=ttyAMA0 earlycon systemd.show_status=true/' e.conf; mcopy -o -i arr.raw e.conf ::/loader/entries/libilos.conf; rm e.conf
truncate -s 14G disco.img
L=$(sudo losetup -fP --show --sector-size 4096 disco.img); trap 'sudo losetup -d $L 2>/dev/null || true' EXIT
printf 'label: gpt\nname=cache, size=384MiB, type=uefi\nname=userdata\n' | sudo sfdisk -q "$L"; sudo partx -u "$L"; sudo udevadm settle
sudo dd if=arr.raw of="${L}p1" bs=4M status=none; sudo dd if=sis.raw of="${L}p2" bs=4M conv=sparse status=none; sync
# La tarjeta de red del emulador hace de cable USB
mkdir -p m; sudo mount "${L}p2" m; printf '[Match]\nMACAddress=52:54:00:12:34:56\n[Link]\nName=usb0\n' | sudo tee m/etc/systemd/network/10-emulador.link >/dev/null; sudo ln -s /dev/null m/etc/systemd/system/libilos-usb-red.service; sudo umount m; sudo losetup -d "$L"; trap - EXIT; rm sis.raw arr.raw
cp $UEFI/AAVMF_VARS.fd vars.fd; rm -f serie-*.log
[ -z "${LLAVE:-}" ] || install -m600 "$LLAVE" llave
entra() { ssh -i llave -p 2222 -o IdentitiesOnly=yes -o BatchMode=yes -o ConnectTimeout=5 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR libil@127.0.0.1 "$@"; }
for v in 1 2; do
	timeout "$S" qemu-system-aarch64 -M virt,acpi=off -cpu cortex-a76 -smp 4 -m 1500 -display none -serial file:serie-$v.log -no-reboot \
		-drive if=pflash,format=raw,readonly=on,file=$UEFI/AAVMF_CODE.fd -drive if=pflash,format=raw,file=vars.fd \
		-drive if=none,file=disco.img,format=raw,id=d -device virtio-blk-pci,drive=d,logical_block_size=4096,physical_block_size=4096 \
		-netdev user,id=n,net=172.16.42.0/24,host=172.16.42.2,restrict=on,hostfwd=tcp:127.0.0.1:2222-172.16.42.1:22 -device virtio-net-pci,netdev=n,mac=52:54:00:12:34:56,romfile= < /dev/null & Q=$!
	echo "== encendido $v"
	if [ -n "${LLAVE:-}" ]; then
		ok=; i=0; while kill -0 $Q 2>/dev/null; do i=$((i+1)); [ $i -ne 12 ] || grep -aq "Linux version\|systemd\[1\]" serie-$v.log || { echo "El kernel no dice nada"; break; }; ! grep -aq "Failed to start.*ssh.service" serie-$v.log || { echo "SSH no abrió"; break; }; entra true 2>/dev/null && { ok=1; break; }; sleep 3; done
		[ -n "$ok" ] && entra "sh -s $v" < "${REVISA:-/dev/null}" || echo "NO SE PUDO ENTRAR"
		kill $Q 2>/dev/null || true
	fi
	wait $Q || true; sed 's/\x1b\[[0-9;?]*[a-zA-Z]//g' serie-$v.log | tr -d '\r' | cut -c1-150 > serie-$v.txt; grep -E 'FAILED|panic|Kernel panic' serie-$v.txt | head -20 || true
done
