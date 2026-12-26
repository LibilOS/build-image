#!/bin/bash
# En la máquina virtual: arma un repositorio apt local con lo que hay en salida/ (solo la versión más nueva de cada paquete).
# Aún no va firmado: la firma llega con la beta y con una clave que solo tenga la persona responsable.
set -euo pipefail
L=$(cd "$(dirname "$0")/../.." && pwd); R=$L/salida/repo; rm -rf "${R:?}"; mkdir -p "$R"
for f in "$L"/salida/*.deb; do n=$(dpkg-deb -f "$f" Package); v=$(dpkg-deb -f "$f" Version); a=$(ls "$R/${n}"_*.deb 2>/dev/null || true)
	if [ -z "$a" ]; then cp "$f" "$R/"; elif dpkg --compare-versions "$v" gt "$(dpkg-deb -f "$a" Version)"; then rm "$a"; cp "$f" "$R/"; fi; done
cd "$R"; apt-ftparchive packages . > Packages; gzip -k Packages; apt-ftparchive -o APT::FTPArchive::Release::Origin=LibilOS -o APT::FTPArchive::Release::Suite=pruebas release . > /tmp/Release.$$; mv /tmp/Release.$$ Release
echo "LISTO $(ls ./*.deb | wc -l) paquetes en salida/repo"
