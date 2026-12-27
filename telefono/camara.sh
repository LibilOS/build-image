#!/bin/sh
# Dentro de LibilOS: prueba la captura de cámara. No instala nada: los módulos se cargan en memoria y un reinicio los quita.
# Las fotos se quedan en Imágenes/prueba-camara; el registro solo lleva números. Uso: camara.sh prueba
set -eu; cd "$(dirname "$0")"
[ "${1:-}" = prueba ] || { echo "Uso: $0 prueba"; exit 1; }
[ "$(id -u)" = 0 ] || { echo "Ejecútalo con sudo"; exit 1; }
sha256sum -c --quiet SHA256SUMS || { echo "Archivos dañados: no cargo nada"; exit 1; }
[ "$(uname -r)" = 7.3.11-libilos ] || { echo "El kernel no es el esperado: no cargo nada"; exit 1; }
[ -d /sys/firmware/devicetree/base/soc@0/camss@acb3000 ] || { echo "Este equipo no describe la cámara: no cargo nada"; exit 1; }
U=libil; F=/home/$U/Imágenes/prueba-camara; R=registro.txt; T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
desde=$(date +%s)
guarda() { { echo ==== kernel; journalctl -k --since "@$desde" --no-pager -o short-precise; } >> $R 2>&1 || true; chown $U: $R; sync; }
date > $R; sync
if grep -q '^qcom_camss ' /proc/modules; then
	cmp -s SHA256SUMS /run/libilos-camara || { echo "Sigue cargada la versión anterior. Reinicia el teléfono y repite."; exit 1; }
	echo "El módulo ya está cargado: repito la captura." | tee -a $R
else
	modprobe -a videobuf2-dma-sg videobuf2-v4l2 v4l2-async v4l2-fwnode
	rm -f /run/libilos-camara
	echo "Cargo el módulo de captura..." | tee -a $R; sync
	{ grep -q "^camara_bus " /proc/modules || insmod ./camara_bus.ko; } && insmod ./qcom-camss.ko || { guarda; echo "NO CARGÓ. Avísame y leo el registro."; exit 1; }
	cp SHA256SUMS /run/libilos-camara
fi
i=0; while [ $i -lt 10 ] && ! ls /dev/media* > /dev/null 2>&1; do sleep 1; i=$((i + 1)); done
ls /dev/media* > /dev/null 2>&1 || { guarda; echo "CARGÓ, pero no aparece la cámara. Avísame y leo el registro."; exit 1; }
bien=0
toma() { # nombre sensor receptor ganancia
	echo "== $1" | tee -a $R; sync
	if timeout -k 3 30 ./fotocam "$2" "$3" "$T/$1.bmp" "$4" > "$T/s" 2>&1; then r=0; else r=$?; fi
	cat "$T/s" >> $R; tail -2 "$T/s"
	if [ -s "$T/$1.bmp" ]; then
		runuser -u $U -- mkdir -p "$F"
		ffmpeg -v error -y -i "$T/$1.bmp" "$T/$1.png" < /dev/null 2>> $R && install -o $U -g $U -m 600 "$T/$1.png" "$T/$1.sale" && runuser -u $U -- sh -c 'cat > "$1"' x "$F/$1.png" < "$T/$1.sale" && echo "Foto en Imágenes/prueba-camara/$1.png"
	fi
	[ $r = 0 ] && bien=$((bien + 1)) || echo "$1 terminó con $r" | tee -a $R
}
echo "Primero la frontal: mira hacia la pantalla, con luz."; sleep 3
toma frontal ov16a1q msm_csiphy3 512
echo "Ahora la macro trasera: apunta a algo con luz."; sleep 5
toma macro s5k5e9 msm_csiphy2 128
guarda
echo "LISTO: $bien de 2 cámaras dieron imagen. Un reinicio lo quita todo."
