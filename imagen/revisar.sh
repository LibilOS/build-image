#!/bin/sh
# Dentro del sistema recién arrancado en el emulador (lo llama emular.sh). Argumento: número de encendido.
n=0; while [ "$(systemctl is-system-running 2>/dev/null)" = starting ] && [ $n -lt 40 ]; do n=$((n+1)); sleep 3; done
echo "estado: $(systemctl is-system-running)"; echo "fallidos:"; systemctl --failed --no-legend --plain
echo "raíz: $(findmnt -no SOURCE,FSTYPE,OPTIONS /)"; df -h / | tail -1
echo "opciones: $(cat /proc/cmdline)"; uname -rv; cat /etc/machine-id | wc -c
echo "claves SSH: $(ls /etc/ssh/ssh_host_*_key | wc -l)"; echo "cuenta: $(id)"
echo "administrador sin contraseña: $(sudo -n true 2>&1 | head -1)"; sudo -n -l 2>&1 | tail -3
for s in libilos-clave libilos-hora libilos-datos libilos-cortafuegos libilos-direcciones libilos-nfc libilos-sensores libilos-sesion libilos-gps.socket libilos-despertador 81voltd ModemManager NetworkManager bluetooth hexagonrpcd rmtfs tqftpserv; do echo "  $s $(systemctl is-enabled $s 2>&1) $(systemctl is-active $s)"; done
systemctl --user list-unit-files --state=enabled --no-legend --plain | awk '{print $1}' | tr '\n' ' '; echo
systemctl --user --failed --no-legend --plain
echo "idiomas: $(locale -a | grep utf8 | tr "\n" " ")"; dpkg-query -W libilos-settings libilos-shell
echo "errores del registro:"; journalctl -b -p err --no-pager -o cat 2>/dev/null | sort | uniq -c | sort -rn | head -15
