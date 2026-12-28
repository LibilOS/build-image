# LibilOS: construcción

Construye paquetes `.deb`, kernel e imágenes completas de LibilOS para cualquier dispositivo definido en `device/<fabricante>/<modelo>/device.conf` (por defecto `DEVICE=xiaomi/miatoll`).

| Archivo / carpeta | Qué hace |
|---|---|
| `dispositivo.sh` | Carga el perfil `device/$DEVICE/device.conf` |
| `entorno.sh` | Prepara la raíz Debian con overlay donde se compila |
| `Containerfile` | Imagen Docker/Podman reproducible para compilar paquetes sin VM |
| `paquete.sh REPOSITORIO` | Compila, prueba y deja el `.deb` en `salida/` |
| `reunir.sh NOMBRE PAQUETES` | Arma una carpeta que se instala sin Internet y la prueba |
| `kernel/` | Configurar, compilar (`compilar.sh`) y empaquetar Linux (`empaquetar.sh`) según `DEVICE` |
| `imagen/` | Imagen limpia: `construir.sh` crea la raíz, `particiones.sh` las imágenes y `emular.sh` las arranca |
| `telefono/` | Instaladores y utilidades de prueba para teléfono (`instalar-limpio.sh` y `primera-clave.sh` corren en el host) |

## Imagen limpia

```bash
export DEVICE=xiaomi/miatoll
export KERNEL_SRC=~/k73/linux KERNEL_OUT=~/k73/imagen
bash kernel/configurar.sh && bash kernel/compilar.sh && bash kernel/empaquetar.sh 2
bash paquete.sh "device/$DEVICE"
FIRMWARE=... SENSORES=... LLAVE_PUB=... bash imagen/construir.sh
GESTOR=~/imagen/BOOTAA64.EFI bash imagen/particiones.sh ../../salida/limpia
LLAVE=... REVISA=imagen/revisar.sh bash imagen/emular.sh ../../salida/limpia
```

## Compilar un paquete con contenedor (Docker / Podman)

```bash
docker build -t libilos-builder -f build/image/Containerfile build/image
docker run --rm -v "$PWD:/trabajo/libilos" -w /trabajo/libilos libilos-builder \
  bash -c "cd apps/calculator && dpkg-buildpackage -b -us -uc"
```

Con `LLAVE_PUB` la imagen es **de desarrollo**: abre SSH por USB con esa llave. No se publica. El firmware se extrae del propio equipo y tampoco se publica.

Nunca se guardan aquí firmware, llaves, imágenes ni paquetes compilados. Licencia: GPL-3.0-or-later.
