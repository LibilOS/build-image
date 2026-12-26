#!/bin/bash
# Pone al día los Cargo.lock que no coinciden con su Cargo.toml, sin subir versiones ya elegidas.
cd "$(dirname "$0")/../.."; for t in system/*/Cargo.toml libs/ui-kit/rust/Cargo.toml apps/*/Cargo.toml; do d=$(dirname $t); a=$(md5sum < $d/Cargo.lock 2>/dev/null)
	sudo chroot ~/obra/raiz env CARGO_HOME=/obra/cargo cargo update --workspace --manifest-path /trabajo/libilos/$t ${RED:---offline} >/dev/null 2>/tmp/candado || { echo "FALLA $d"; tail -3 /tmp/candado; }
	[ "$a" = "$(md5sum < $d/Cargo.lock)" ] || echo "actualizado $d"; done
