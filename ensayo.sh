#!/bin/bash
# En la máquina virtual: abre una app en una pantalla virtual y corre su recorrido, sin instalarla.
# Uso: ensayo.sh apps/clock [recorrido.py]   Las capturas quedan en salida/fotos/NOMBRE/
set -u; L=$(cd "$(dirname "$0")/../.." && pwd); r=$1; n=${ID:-$(basename "$r")}; O=$HOME/obra/raiz; F=$L/salida/fotos/$n; mkdir -p "${F:?}"; rm -f "${F:?}"/*.png
G=${2:-$L/$r/pruebas/recorrido.py}; D=/tmp/ensayo-libilos/${n:?}; X=${O:?}$D
sudo rm -rf "${O:?}/tmp/ensayo-libilos/${n:?}"; sudo mkdir -p $X; sudo cp "$G" $X/recorrido.py; sudo cp "$L/build/image/ensayo.py" "$L/build/image/dentro.sh" "$L/build/image/modem-falso.py" $X/; sudo cp -r "$L/$r" $X/app; [ -d "$L/$r/pruebas/datos" ] && sudo cp -r "$L/$r/pruebas/datos" $X/datos
sudo mkdir -p $O/usr/share/libilos/kit; sudo cp -r "$L"/libs/ui-kit/{qml,fuentes} $O/usr/share/libilos/kit/
sudo chroot $O chown -R libil:libil $D; sudo chroot $O runuser -u libil -- timeout ${T:-110} env COMPOSITOR=${COMPOSITOR:-} E=$D bash $D/dentro.sh "$n" "$r"; s=$?
sudo sh -c "cp $X/fotos/*.png '$F/'" 2>/dev/null; exit $s
