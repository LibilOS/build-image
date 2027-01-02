#!/bin/bash
# En la máquina virtual: un teléfono de mentira que se queda encendido, con pantalla táctil, para probar la imagen completa.
# Usa la disposición del equipo: cache (arranque), super (sistema) y userdata (datos). No prueba nada del equipo real.
# Uso: vivo.sh crea CARPETA-DE-IMAGENES | enciende | espera | entra [orden] | foto ARCHIVO.png | toca X Y | desliza X1 Y1 X2 Y2 (en una pantalla de 540x1200) | boton (encendido) | escribe CARPETA datos|super|cache… | mete PAQUETE.deb… | apaga | estado
# Las posiciones van de 0 a 1000 en cada eje. LLAVE=archivo de la llave SSH de desarrollo.
set -euo pipefail; T=${TRABAJO:-$HOME/imagen}/vivo; UEFI=/usr/share/AAVMF; mkdir -p "$T"; o=$1; shift; [ "$o" != crea ] || I=$(cd "$1" && pwd); cd "$T"
entra() { ssh -i llave -p 2223 -o IdentitiesOnly=yes -o BatchMode=yes -o ConnectTimeout=6 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR libil@127.0.0.1 "$@"; }
ajusta() { # lo que solo hace falta aquí: red, pantalla sin aceleración y administrar sin contraseña
	printf '[Match]\nMACAddress=52:54:00:12:34:56\n[Link]\nName=usb0\n' | sudo tee m/etc/systemd/network/10-emulador.link >/dev/null; sudo ln -sf /dev/null m/etc/systemd/system/libilos-usb-red.service
	printf 'virtio_gpu\nvirtio_input\n' | sudo tee m/etc/modules-load.d/emulador.conf >/dev/null; sudo mkdir -p m/etc/systemd/system/libilos-sesion.service.d; printf '[Service]\nEnvironment=LIBGL_ALWAYS_SOFTWARE=1\n' | sudo tee m/etc/systemd/system/libilos-sesion.service.d/emulador.conf >/dev/null
	# Solo aquí: administrar sin contraseña, para poder revisar por dentro.
	echo 'libil ALL=(ALL) NOPASSWD: ALL' | sudo tee m/etc/sudoers.d/emulador >/dev/null; sudo chmod 440 m/etc/sudoers.d/emulador
}
arranque() { # el menú, sin la descripción del equipo real y con consola por serie
	cp "$I/arranque.img" arr.raw; export MTOOLS_SKIP_CHECK=1
	mcopy -n -i arr.raw ::/loader/entries/libilos.conf e.conf; sed -i '/^devicetree/d; s/console=tty0/console=tty0 console=ttyAMA0/' e.conf; mcopy -o -i arr.raw e.conf ::/loader/entries/libilos.conf; rm e.conf
}
vive() { [ -s pid ] && kill -0 "$(cat pid)" 2>/dev/null; }
qmp() { python3 - "$@" <<'P'
import json,socket,sys,time
s=socket.socket(socket.AF_UNIX);s.connect('qmp');f=s.makefile('rw');f.readline()
def d(x,a=None):
    f.write(json.dumps({'execute':x,**({'arguments':a} if a else {})})+'\n');f.flush()
    while True:
        r=json.loads(f.readline())
        if 'return' in r or 'error' in r: return r
d('qmp_capabilities')
def mt(t,**k): return {'type':'mtt','data':{'type':t,'slot':0,'tracking-id':k.get('id',1),'axis':k.get('axis','x'),'value':k.get('value',0)}}
def pon(x,y,t=None):
    e=[mt(t)] if t else []
    d('input-send-event',{'events':e+[mt('data',axis='x',value=int(x*32767/540)),mt('data',axis='y',value=int(y*32767/1200))]})
q=sys.argv[1];v=[float(x) for x in sys.argv[2:] if q!='foto']
if q=='foto': r=d('screendump',{'filename':sys.argv[2],'format':'png'}); print(r.get('error',''))
elif q=='toca': pon(*v,t='begin');time.sleep(.12);d('input-send-event',{'events':[mt('end',id=-1)]})
elif q=='boton':
    for b in (True,False): d('input-send-event',{'events':[{'type':'key','data':{'down':b,'key':{'type':'qcode','data':'power'}}}]});time.sleep(.12)
elif q=='desliza':
    n=24
    for i in range(n+1): pon(v[0]+(v[2]-v[0])*i/n,v[1]+(v[3]-v[1])*i/n,t='begin' if i==0 else 'update');time.sleep(.016)
    d('input-send-event',{'events':[mt('end',id=-1)]})
elif q=='apaga': d('system_powerdown')
P
}
case $o in
crea) ! vive || { echo "Está encendido"; exit 1; }
	rm -f disco.img; arranque
	truncate -s 14G disco.img; L=$(sudo losetup -fP --show --direct-io=on --sector-size 4096 disco.img); trap 'sudo losetup -d $L 2>/dev/null || true' EXIT
	printf 'label: gpt\nname=cache, size=384MiB, type=uefi\nname=super, size=8GiB\nname=userdata\n' | sudo sfdisk -q "$L"; sudo partx -u "$L" || true; sudo udevadm settle
	sudo dd if=arr.raw of="${L}p1" bs=4M status=none; sudo simg2img "$I/sistema.img" "${L}p2"; sudo dd if="$I/datos.img" of="${L}p3" bs=4096 status=none; sync
	mkdir -p m; sudo mount "${L}p2" m; ajusta; sudo umount m; rm arr.raw; cp $UEFI/AAVMF_VARS.fd vars.fd; install -m600 "${LLAVE:?}" llave; du -h disco.img; echo CREADO ;;
enciende) ! vive || { echo "Ya está encendido"; exit 0; }; rm -f qmp; : > serie.log
	setsid nohup qemu-system-aarch64 -M virt,acpi=off -cpu "${CPU:-cortex-a76}" -accel tcg,thread=multi,tb-size=512 -smp 4 -m "${MEMORIA:-1900}" -display none -serial file:serie.log -no-reboot -qmp unix:qmp,server=on,wait=off -pidfile pid \
		-drive if=pflash,format=raw,readonly=on,file=$UEFI/AAVMF_CODE.fd -drive if=pflash,format=raw,file=vars.fd \
		-drive if=none,file=disco.img,format=raw,id=d,discard=unmap -device virtio-blk-pci,drive=d,logical_block_size=4096,physical_block_size=4096 \
		-device virtio-gpu-pci,xres=540,yres=1200 -device virtio-multitouch-pci -device virtio-keyboard-pci -device virtio-rng-pci \
		-netdev user,id=n,net=172.16.42.0/24,host=172.16.42.2,restrict=on,hostfwd=tcp:127.0.0.1:2223-172.16.42.1:22 -device virtio-net-pci,netdev=n,mac=52:54:00:12:34:56,romfile= < /dev/null > qemu.log 2>&1 & sleep 2; vive && echo ENCENDIDO || { cat qemu.log; exit 1; } ;;
espera) for i in $(seq 1 "${1:-18}"); do vive || { echo APAGADO; exit 1; }; entra true 2>/dev/null && { echo LISTO; exit 0; }; sleep 3; done; tail -c 600 serie.log; exit 1 ;;
entra) entra "$@" ;;
foto) qmp foto "$T/foto.png"; cp foto.png "$1" ;;
toca | desliza | boton) qmp $o "$@" ;;
apaga) entra 'sudo systemctl poweroff' >/dev/null 2>&1 || qmp apaga || true; for i in $(seq 1 40); do vive || { echo APAGADO; exit 0; }; sleep 1; done; kill "$(cat pid)"; echo "APAGADO a la fuerza" ;;
mete) ! vive || { echo "Apágalo antes"; exit 1; }; # instala paquetes en el sistema apagado
	L=$(sudo losetup -fP --show --direct-io=on --sector-size 4096 disco.img); mkdir -p m; trap 'sudo umount -R m 2>/dev/null; sudo losetup -d $L 2>/dev/null || true' EXIT; sudo mount "${L}p2" m; for d in proc sys dev; do sudo mount --bind /$d m/$d; done
	sudo mkdir -p m/tmp/mete; for f in "$@"; do sudo touch "m/tmp/mete/${f##*/}"; sudo mount --bind "$f" "m/tmp/mete/${f##*/}"; done; sudo chroot m sh -c 'DEBIAN_FRONTEND=noninteractive dpkg '"${FORZAR:-}"' -i /tmp/mete/*.deb 2>&1 | grep -E "^Setting|rror" ; true'; sudo umount m/tmp/mete/*; sudo rm -r m/tmp/mete ;;
escribe) ! vive || { echo "Apágalo antes"; exit 1; }; I=${1:?carpeta de imágenes}; shift; # como fastboot: «escribe CARPETA datos», «escribe CARPETA super cache»
	L=$(sudo losetup -fP --show --direct-io=on --sector-size 4096 disco.img); sudo udevadm settle; [ -b "${L}p3" ]; mkdir -p m; trap 'mountpoint -q m && sudo umount m; sudo losetup -d $L 2>/dev/null || true' EXIT
	for x in "$@"; do case $x in datos) sudo dd if="$I/datos.img" of="${L}p3" bs=1M conv=fsync status=none ;; super) sudo simg2img "$I/sistema.img" "${L}p2"; sudo mount "${L}p2" m; ajusta; sudo umount m ;; cache) arranque; sudo dd if=arr.raw of="${L}p1" bs=4M status=none; rm arr.raw ;; esac; done; echo ESCRITO ;;
emula) ! vive || exit 1; L=$(sudo losetup -fP --show --direct-io=on --sector-size 4096 disco.img); mkdir -p m; sudo mount "${L}p2" m; ajusta; sudo umount m; sudo losetup -d "$L" ;;
estado) vive && echo encendido || echo apagado ;;
esac
