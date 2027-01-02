#!/bin/bash
# En la máquina virtual: construye el paquete .deb de un repositorio y lo deja en salida/.
# Uso: paquete.sh system/shell    Requiere entorno.sh.
set -euo pipefail
L=$(cd "$(dirname "$0")/../.." && pwd); r=$1; n=$(basename "$r"); O=~/obra/raiz; S=$L/salida; mkdir -p "$S"
[ -f "$L/$r/debian/control" ] || { echo "$r no genera paquete"; exit 1; }
if grep -q '^Section: kernel' "$L/$r/debian/control"; then
	# Los módulos usan la fuente del kernel, que está fuera de la raíz de compilación
	T=$(mktemp -d); cp -r "$L/$r" "$T/$n"; cd "$T/$n"
	export KERNEL_SRC=${KERNEL_SRC:-$HOME/k73/linux} KERNEL_OUT=${KERNEL_OUT:-$HOME/k73/out}
	dpkg-buildpackage -b -us -uc > "$S/$n.log" 2>&1 || { tail -30 "$S/$n.log"; exit 1; }
	mv "$T"/*.deb "$S/"; rm -rf "$T"
else
	mountpoint -q $O || { echo "Falta entorno.sh"; exit 1; }
	sudo rm -rf "$O/obra/paquete/$n"; sudo mkdir -p "$O/obra/paquete/$n"
	sudo cp -r "$L/$r" "$O/obra/paquete/$n/fuente"; sudo rm -rf "$O/obra/paquete/$n/fuente/.git"
	# Los núcleos usan la biblioteca común en ../../libs/ui-kit. Se copia una sola vez aunque se construyan varios a la vez.
	sudo flock "$O/obra/paquete/.libs" sh -c 'mkdir -p "$1/obra/paquete/libs/ui-kit" && cp -rT "$2/libs/ui-kit/rust" "$1/obra/paquete/libs/ui-kit/rust" && cp -rT "$2/libs/ui-kit/nativo" "$1/obra/paquete/libs/ui-kit/nativo"' _ "$O" "$L"
	# Lo hecho con libilos-ui la compila junto; la Shell nueva usa además el núcleo de la anterior.
	J=/obra/objetivo
	if grep -q libilos-ui "$L/$r/Cargo.toml" 2>/dev/null; then
		J=/obra/objetivo-ui
		sudo flock "$O/obra/paquete/.libs" rsync -a --delete --exclude target "$L/libs/libilos-ui" "$O/obra/paquete/libs/"
		[ "$n" != shell-v2 ] || sudo rsync -a --delete --exclude .git --exclude target "$L/system/shell" "$O/obra/paquete/$n/"
	fi
	sudo chroot $O env LANG=C.UTF-8 CARGO_HOME=/obra/cargo CARGO_TARGET_DIR="$J" CARGO_NET_OFFLINE="${CARGO_NET_OFFLINE:-true}" \
		flock /obra/paquete/.turno sh -c "cd /obra/paquete/$n/fuente && dpkg-buildpackage -b -us -uc" > "$S/$n.log" 2>&1 || { tail -30 "$S/$n.log"; exit 1; }
	cp "$O/obra/paquete/$n/"*.deb "$S/"
fi
grep -E "^test result" "$S/$n.log" || true
echo "LISTO $r"
