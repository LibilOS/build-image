#!/bin/bash
# Une la base Debian, el kernel y lo propio del teléfono. En la máquina virtual.
set -eu; cd "$(dirname "$0")"; R=~/raiz; O=~/k73/out; S=$PWD/salida
K=$(cat $O/include/config/kernel.release); echo "kernel $K"
# Los entornos de la Shell se apoyan en esta raíz: hay que soltarlos antes de rehacerla
for m in ~/obra/raiz ~/limpia/raiz; do if mountpoint -q $m; then echo "ALTO: desmonta $m"; exit 1; fi; done
sudo rm -rf --one-file-system $R; mkdir $R; sudo tar -xpf $S/debian-base.tar -C $R --numeric-owner
D=../../../device/xiaomi/miatoll
[ -d firmware ] || { echo "Falta firmware/: se extrae del propio teléfono y no se publica"; exit 1; }
sudo cp -r --no-preserve=ownership archivos/. $R/; sudo cp -r --no-preserve=ownership $D/archivos/. $R/; sudo cp -r --no-preserve=ownership firmware/. $R/usr/lib/firmware/
sudo clang -O2 -static -o $R/usr/lib/libilos/reencender-pantalla reencender-pantalla.c
# Manda el firmware del teléfono sobre el genérico de Debian
(cd firmware; find . -name "*.zst") | while read f; do sudo rm -f "$R/usr/lib/firmware/${f%.zst}"; done
sudo chmod 755 $R/usr/lib/libilos/* $R/etc/initramfs-tools/hooks/libilos $R/etc/initramfs-tools/scripts/libilos
sudo make -s -C ~/k73/linux O=$O ARCH=arm64 LLVM=1 INSTALL_MOD_PATH=$R/usr INSTALL_MOD_STRIP=1 modules_install
sudo rm -f $R/usr/lib/modules/$K/build $R/usr/lib/modules/$K/source
sudo cp $O/.config $R/boot/config-$K
# Temporal, hasta validar el medidor de batería: que un porcentaje falso no apague el equipo
sudo sed -i 's/^AllowRiskyCriticalPowerAction=.*/AllowRiskyCriticalPowerAction=true/; s/^CriticalPowerAction=.*/CriticalPowerAction=Ignore/' $R/etc/UPower/UPower.conf
echo libilos | sudo tee $R/etc/hostname >/dev/null; printf '127.0.0.1 localhost\n127.0.1.1 libilos\n::1 localhost\n' | sudo tee $R/etc/hosts >/dev/null
printf '# La raíz la monta el arranque de LibilOS\n' | sudo tee $R/etc/fstab >/dev/null
printf 'es_MX.UTF-8 UTF-8\nen_US.UTF-8 UTF-8\n' | sudo tee $R/etc/locale.gen >/dev/null
printf '[zram0]\nzram-size = ram / 2\ncompression-algorithm = zstd\n' | sudo tee $R/etc/systemd/zram-generator.conf >/dev/null
printf 'MODULES=list\nCOMPRESS=zstd\n' | sudo tee $R/etc/initramfs-tools/conf.d/libilos >/dev/null
sudo cp "${LLAVE_PUB:?Indica la llave pública SSH del equipo de desarrollo}" $R/root/llave.pub
for d in proc sys dev; do sudo mount --bind /$d $R/$d; done
trap 'for d in dev sys proc; do sudo umount $R/$d; done' EXIT
sudo chroot $R /bin/bash -eu <<'C'
export LANG=C DEBIAN_FRONTEND=noninteractive
locale-gen >/dev/null; echo LANG=es_MX.UTF-8 > /etc/locale.conf; ln -sf /usr/share/zoneinfo/America/Mexico_City /etc/localtime
useradd -m -u 10000 -s /bin/bash -c LibilOS libil
for g in sudo audio video render input netdev plugdev dialout bluetooth; do getent group $g >/dev/null && usermod -aG $g libil; done
install -d -m700 -o libil -g libil /home/libil/.ssh; install -m600 -o libil -g libil /root/llave.pub /home/libil/.ssh/authorized_keys; rm /root/llave.pub
rm -f /etc/ssh/ssh_host_*; : > /etc/machine-id
systemctl enable -q ssh systemd-networkd NetworkManager ModemManager systemd-resolved systemd-timesyncd libilos-usb-red libilos-pantalla rmtfs tqftpserv bluetooth
systemctl disable -q systemd-networkd-wait-online NetworkManager-wait-online 2>/dev/null || true
K=$(ls /usr/lib/modules); depmod $K; update-initramfs -c -k $K 2>&1 | tail -5; ls -l /boot; lsinitramfs /boot/initrd.img-$K | grep -E "scripts/libilos|focaltech|blkid|systemd-udevd" 
passwd -S libil; systemctl is-enabled rmtfs tqftpserv ssh
C
sudo tee $R/etc/systemd/system/libilos-ssh-claves.service >/dev/null <<'U'
[Unit]
Description=Crea las claves SSH propias del equipo
Before=ssh.service
ConditionPathExists=!/etc/ssh/ssh_host_ed25519_key
[Service]
Type=oneshot
ExecStart=/usr/bin/ssh-keygen -A
[Install]
WantedBy=multi-user.target
U
sudo ln -sf ../libilos-ssh-claves.service $R/etc/systemd/system/multi-user.target.wants/
echo ensamblado
