#!/bin/bash
# En la máquina virtual: compila rápido, sin empaquetar, para ensayar. Uso: compilar.sh [prueba] kit|apps/clock…
set -u; O=${OBRA:-$HOME/obra}/raiz; P=${LIBILOS_CHROOT_WORK:-/trabajo/libilos}; t=build; [ "${1:-}" = prueba ] && { t=test; shift; }
C="env LANG=C.UTF-8 CARGO_HOME=/obra/cargo CARGO_TARGET_DIR=/obra/objetivo CARGO_NET_OFFLINE=${CARGO_NET_OFFLINE:-true}"
for r in "$@"; do
	if [ "$r" = kit ]; then
		sudo chroot $O sh -c "mkdir -p /obra/kit; cd /obra/kit; [ -f build.ninja ] || cmake -S $P/libs/ui-kit -B . -G Ninja -DCMAKE_BUILD_TYPE=Release >/dev/null; cmake --build . 2>&1 | tail -25"
	elif [ "$r" = system/shell ] && [ $t = build ]; then
		sudo chroot $O $C sh -c "cd $P/$r && cargo build 2>&1 | grep -E '^(warning|error)|-->' | tail -30; mkdir -p /obra/shell; cd /obra/shell; [ -f build.ninja ] || cmake -S $P/$r -B . -G Ninja -DCMAKE_BUILD_TYPE=Release -DNUCLEO=/obra/objetivo/debug/liblibilos_nucleo.a >/dev/null 2>&1; cmake --build . 2>&1 | grep -E 'rror' -A5 | tail -25"
	elif [ "$r" = system/keyboard ] && [ $t = build ]; then
		sudo chroot $O $C sh -c "cd $P/$r && cargo build 2>&1 | grep -E '^(warning|error)|-->' | tail -30; mkdir -p /obra/keyboard; cd /obra/keyboard; [ -f build.ninja ] || cmake -S $P/$r -B . -G Ninja -DCMAKE_BUILD_TYPE=Release -DNUCLEO=/obra/objetivo/debug/liblibilos_teclado.a >/dev/null 2>&1; cmake --build . 2>&1 | grep -E 'rror' -A5 | tail -25"
	else
		sudo chroot $O $C sh -c "cd $P/$r && cargo $t 2>&1 | grep -vE '^ *(Compiling|Downloaded|Downloading|Locking|Updating|Adding|running 0|Doc-tests)' | tail -${LINEAS:-45}"
	fi
done
