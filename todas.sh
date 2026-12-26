#!/bin/bash
# Dentro de la ventana ya abierta: lanza cada app instalada, la fotografía y anota fallos. Fotos en salida/fotos/todas.
V=$HOME/ventana; F=/trabajo/libilos/salida/fotos/todas; mkdir -p "$F"; rm -f "$F"/*.png
cat > "$V/zocalo/todas.sh" <<'X'
export XDG_RUNTIME_DIR=/run/user/$(id -u) HOME=/home/libil LANG=es_MX.UTF-8 QT_QPA_PLATFORM=wayland GSK_RENDERER=cairo LIBGL_ALWAYS_SOFTWARE=1 WLR_RENDERER=pixman XDG_CURRENT_DESKTOP=LibilOS:GNOME
export WAYLAND_DISPLAY=$(cd $XDG_RUNTIME_DIR; ls -d wayland-? | tail -1) DBUS_SESSION_BUS_ADDRESS=unix:path=$XDG_RUNTIME_DIR/bus; cd
for d in /usr/share/applications/org.libilos.*.desktop; do
  n=$(basename $d .desktop); n=${n#org.libilos.}; o=$(sed -n 's/^Exec=//p' $d | head -1 | sed 's/ %.//'); m=$(date +%s%N)
  $o > /zocalo/$n.log 2>&1 & p=$!; sleep ${PAUSA:-5}; grim -s 1 /zocalo/$n.png
  if kill -0 $p 2>/dev/null; then r=BIEN; else wait $p; r="SALIÓ $?"; fi
  echo "$n: $r · $(ps -o rss= -p $p | awk '{print int($1/1024)" MB"}') · $(grep -ciE 'error|referenceerror|typeerror' /zocalo/$n.log) avisos"; [ -n "${q:-}" ] && kill $q 2>/dev/null; q=$p
done; kill $q
X
sudo systemd-run --quiet --wait --pipe --machine=libilos-ventana --uid=libil -- bash /zocalo/todas.sh; sudo mv "$V"/zocalo/*.png "$F"/
