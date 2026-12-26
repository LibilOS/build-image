#!/bin/sh
# Quita LibilOS sobre Debian y su entrada de arranque. Borra /libilos/debian, incluido lo guardado dentro.
set -eu
[ "$(id -u)" = 0 ] || { echo "Ejecútalo con sudo"; exit 1; }
[ ! -d /run/libilos-disco/libilos ] || { echo "Arranca antes el otro sistema"; exit 1; }
rm -f /boot/loader/entries/libilos.conf; rm -rf /boot/libilos73
[ -s /libilos/loader.conf.antes ] && cp /libilos/loader.conf.antes /boot/loader/loader.conf || rm -f /boot/loader/loader.conf
rm -rf --one-file-system /libilos/debian /libilos/nuevo; sync; echo "QUITADO."
