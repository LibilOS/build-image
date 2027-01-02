#!/bin/bash
# En la máquina virtual: compila en modo final algo hecho con libilos-ui. Uso: compilar-ui.sh libs/libilos-ui|system/shell-v2|apps/settings-v2 [argumentos de cargo]
set -u; O=${OBRA:-$HOME/obra}/raiz; r=$1; shift
sudo chroot $O env LANG=C.UTF-8 CARGO_HOME=/obra/cargo CARGO_TARGET_DIR=/obra/objetivo-ui CARGO_TERM_COLOR=never \
	sh -c "cd /trabajo/libilos/$r && cargo ${*:-build --release} 2>&1" | grep -vE '^ *(Compiling|Downloaded|Downloading|Locking|Updating|Adding|Checking)' | tail -${LINEAS:-60}
