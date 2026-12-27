#!/bin/bash
# Dentro de la raíz de compilación. Cada ensayo usa una carpeta personal nueva.
export E
export HOME=$E/casa XDG_RUNTIME_DIR=$E/run LANG=es_MX.UTF-8 XDG_CURRENT_DESKTOP=LibilOS:GNOME QT_QPA_PLATFORM=wayland QT_WAYLAND_DISABLE_WINDOWDECORATION=1
export WLR_BACKENDS=headless WLR_RENDERER=pixman WLR_LIBINPUT_NO_DEVICES=1 LIBGL_ALWAYS_SOFTWARE=1 TZ=America/Mexico_City
mkdir -p $HOME $E/fotos; mkdir -m700 -p $XDG_RUNTIME_DIR; cd $HOME
printf 'output HEADLESS-1 resolution 1080x2160 scale 2.666667\ndefault_border none\nworkspace_layout tabbed\nfont pango:monospace 1\ntitlebar_padding 1 1\ntitlebar_border_thickness 0\nxwayland disable\nexec sh -c "echo $WAYLAND_DISPLAY > '$E'/wl"\n' > $E/sway.conf
export APP=$1 REPO=$2
# COMPOSITOR=propio ensaya con el de LibilOS en lugar de sway.
[ "${COMPOSITOR:-}" = propio ] && printf '[output:HEADLESS-1]\nmode = 1080x2160\nscale = 2.666667\n' > $E/comp.ini
# El modo escritorio, con la barra de tareas recién compilada.
printf '#!/bin/sh\nexport LIBILOS_BASE=debian\nunset LIBILOS_PRUEBA\nexec /obra/shell/libilos-shell --escritorio > %s/escritorio.log 2>&1\n' "$E" > $E/barra; chmod +x $E/barra; export LIBILOS_ESCRITORIO=$E/barra
dbus-run-session bash -c 'if [ "${COMPOSITOR:-}" = propio ]; then /obra/comp/debug/libilos-compositor -C $E/comp.ini -E "echo \$WAYLAND_DISPLAY > $E/wl; sleep 600" > $E/sway.log 2>&1 & else sway -c $E/sway.conf > $E/sway.log 2>&1 & fi; for i in $(seq 50); do [ -s $E/wl ] && break; sleep .1; done; export WAYLAND_DISPLAY=$(cat $E/wl); cd $E; python3 recorrido.py; s=$?; kill %1; exit $s'
