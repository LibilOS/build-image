#!/bin/bash
# Desde la Mac: pone la primera contraseña de administrador en un LibilOS de desarrollo recién instalado.
set -eu; L=${LLAVE:-$HOME/LibilOS-trabajo/llave-banco}
# Cada instalación crea su propia identidad SSH; esta se guarda aparte.
exec ssh -tt -i "$L" -o IdentitiesOnly=yes -o ConnectTimeout=5 -o StrictHostKeyChecking=accept-new -o UserKnownHostsFile="$HOME/LibilOS-trabajo/base/known_hosts.limpio" libil@172.16.42.1 'sudo /usr/lib/libilos/primera-clave'
