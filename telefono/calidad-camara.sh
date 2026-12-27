#!/bin/sh
# Dentro de LibilOS: mide la imagen ya procesada (brillo y color automáticos) y deja una foto de cada cámara. No instala nada ni pide clave.
set -u; cd "$(dirname "$0")"; F=$HOME/Imágenes/prueba-camara; mkdir -p "$F"
export LD_LIBRARY_PATH=$PWD/lib LIBCAMERA_IPA_MODULE_PATH=$PWD/libcamera LIBCAMERA_IPA_CONFIG_PATH=$PWD/ipa LIBCAMERA_LOG_LEVELS='*:WARN'
S=role=viewfinder,pixelformat=BGR888,width=1600,height=1200; T=$PWD/cuadros; : > calidad.txt; ok=0
foto() { # Según la versión, el archivo trae cabecera o solo los puntos de color
	if [ "$(head -c 2 "$1")" = P6 ]; then ffmpeg -v error -y -i "$1" "$2" < /dev/null
	else p=$(($(stat -c %s "$1") / 1200)); ffmpeg -v error -y -f rawvideo -pixel_format rgb24 -video_size $((p / 3))x1200 -i "$1" -frames:v 1 "$2" < /dev/null; fi
}
for c in "frontal ov16a1q La frontal: mira hacia la pantalla" "macro s5k5e9 La trasera: apunta a algo con luz, a unos 4 cm"; do
	set -- $c; n=$1; id=$(timeout 10 ./cam -l 2>/dev/null | sed -n "s/.*(\(.*$2.*\))/\1/p"); shift 2; echo "== $n. $*"; sleep 4
	[ -n "$id" ] || { echo "no aparece"; continue; }
	timeout -k 3 20 ./cam -c "$id" -s $S -C60 > v.txt 2>&1; echo "== $n velocidad: $?" >> calidad.txt; cat v.txt >> calidad.txt
	v=$(sed -n 's/.*(\([0-9.]*\) fps).*/\1/p' v.txt | tail -20 | awk '{s+=$1} END {if (NR) printf "%.1f", s/NR; else print "sin datos"}')
	mkdir -p "$T"; timeout -k 3 30 ./cam -c "$id" -s $S -C40 -F"$T/c-#.ppm" > f.txt 2>&1; echo "== $n foto: $?" >> calidad.txt; cat f.txt >> calidad.txt
	u=$(ls "$T" | sort | tail -1)
	if [ -n "$u" ] && foto "$T/$u" "$F/$n-procesada.png"; then ok=$((ok + 1)); echo "$v cuadros por segundo; foto en Imágenes/prueba-camara/$n-procesada.png"; else echo "sin foto ($v cuadros por segundo)"; fi
	rm -rf "$T"
done
echo "LISTO: $ok de 2 fotos procesadas."
