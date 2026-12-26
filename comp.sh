#!/bin/bash
# Compila el compositor en modo de desarrollo, o lo comprueba: comp.sh [check|build]
sudo chroot ~/obra/raiz env CARGO_HOME=/obra/cargo CARGO_TARGET_DIR=/obra/comp cargo ${1:-check} --manifest-path /trabajo/libilos/system/compositor/Cargo.toml 2>&1 | grep -E "^(error|warning)|Finished" -A${N:-9} | head -${L:-130} | cut -c1-190
