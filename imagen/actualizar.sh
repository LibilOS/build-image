#!/bin/bash
# Ensambla y genera solo lo que cambia respecto a lo instalado en el teléfono. En la máquina virtual.
set -eu; cd "$(dirname "$0")"; R=~/raiz; O=~/k73/out; K=$(cat $O/include/config/kernel.release); A=$PWD/actualizacion
bash ensamblar.sh
sudo tar -czf $A/modulos.tar.gz --numeric-owner -C $R/usr/lib/modules/$K .
sudo tar -czf $A/archivos.tar.gz --numeric-owner -C $R etc/UPower/UPower.conf etc/systemd/system/hexagonrpcd.service.d etc/systemd/system.conf.d/10-libilos.conf etc/systemd/journald.conf.d/10-libilos.conf usr/share/alsa/ucm2/conf.d/sm8250 etc/systemd/logind.conf.d/10-libilos.conf etc/systemd/system/libilos-pantalla.service usr/lib/libilos/pantalla usr/lib/libilos/reencender-pantalla etc/systemd/system/multi-user.target.wants/libilos-pantalla.service
cp $O/arch/arm64/boot/vmlinuz.efi $A/vmlinuz; cp $O/arch/arm64/boot/dts/qcom/sm7125-xiaomi-joyeuse-huaxing.dtb $A/joyeuse.dtb
sudo cat $R/boot/initrd.img-$K > $A/initrd
cd $A; rm -f SHA256SUMS; sha256sum vmlinuz initrd joyeuse.dtb *.tar.gz *.sh > SHA256SUMS; ls -l
