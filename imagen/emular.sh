# Prueba el arranque real (kernel, initramfs y raíz en carpeta) en QEMU
D=~/emu; sudo rm -rf $D; mkdir -p $D; cd $D
sudo mkdir -p $D/t/libilos; sudo mount --bind ~/raiz $D/t/libilos 2>/dev/null; sudo mkdir -p $D/t/libilos/debian 2>/dev/null; sudo umount $D/t/libilos; sudo rmdir ~/raiz/debian 2>/dev/null
truncate -s 3G d.img; /usr/sbin/mkfs.ext4 -q -U 588eae08-d782-43e1-868f-09cb11181fd7 d.img; sudo mount -o loop d.img $D/t; sudo mkdir -p $D/t/libilos/debian; sudo cp -a ~/raiz/. $D/t/libilos/debian/; sudo umount $D/t
sudo cp ~/raiz/boot/initrd.img-7.3.11-libilos i; sudo chmod 644 i
timeout ${1:-75} qemu-system-aarch64 -M virt -cpu cortex-a76 -smp 4 -m 1400 -nographic -no-reboot -kernel ~/k73/out/arch/arm64/boot/Image -initrd i -drive if=none,file=d.img,format=raw,id=d -device virtio-blk-pci,drive=d \
 -append "boot=libilos libilos.disco=UUID=588eae08-d782-43e1-868f-09cb11181fd7 libilos.raiz=/libilos/debian console=ttyAMA0 loglevel=4 systemd.show_status=true" > salida.log 2>&1 < /dev/null
sed 's/\x1b\[[0-9;?]*[a-zA-Z]//g' salida.log | tr -d '\r' | cut -c1-150 | tail -${2:-60}
