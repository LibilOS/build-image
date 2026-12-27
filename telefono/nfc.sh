#!/bin/sh
# Dentro de LibilOS: pregunta al chip NFC si está ahí. No instala nada ni cambia el arranque; tarda unos segundos.
# Si el firmware protegiera esas patillas, el teléfono se reiniciaría solo: el registro dice en qué paso. Uso: nfc.sh prueba
set -eu; cd "$(dirname "$0")"
[ "$(id -u)" = 0 ] || { echo "Ejecútalo con sudo"; exit 1; }
[ "${1:-}" = prueba ] || { echo "Uso: $0 prueba"; exit 1; }
sha256sum -c --quiet SHA256SUMS || { echo "Archivos dañados: no hago nada"; exit 1; }
[ "$(uname -r)" = 7.3.11-libilos ] || { echo "Este no es el kernel esperado"; exit 1; }
R=$PWD/registro; : > "$R"
for p in 1 2; do
	echo "EMPIEZA paso $p" >> "$R"; sync
	antes=$(dmesg | grep -c nfc-prueba || true)
	insmod ./nfc_prueba.ko paso=$p 2>/dev/null || true
	dmesg | grep nfc-prueba | tail -n +$((antes + 1)) | sed 's/.*nfc-prueba: //' >> "$R"; sync
	grep -q "paso $p terminado" "$R" || { echo "El paso $p no terminó" | tee -a "$R"; break; }
done
chmod 644 "$R"; cat "$R"
if grep -q CONTESTA "$R"; then echo "LISTO: el chip NFC contesta."; else echo "LISTO: el chip NFC no contestó."; fi
