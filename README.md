# LibilOS: construcción

Todo se ejecuta en la máquina virtual Linux, salvo `telefono/`.

| Guion | Qué hace |
|---|---|
| `entorno.sh` | Prepara la raíz Debian donde se compila |
| `paquete.sh REPOSITORIO` | Compila, prueba y deja el `.deb` en `salida/` |
| `reunir.sh NOMBRE PAQUETES` | Arma una carpeta que se instala sin Internet y la prueba |
| `kernel/` | Configurar, compilar (`compilar.sh`) y empaquetar Linux (`empaquetar.sh`) |
| `imagen/` | Imagen limpia: `construir.sh` crea la raíz, `particiones.sh` las dos imágenes y `emular.sh` las arranca |
| `telefono/` | Instaladores que corren en el teléfono. `instalar-limpio.sh` y `primera-clave.sh` corren en la Mac |

## Imagen limpia

```
export KERNEL_OUT=~/k73/imagen
bash kernel/configurar.sh && bash kernel/compilar.sh && bash kernel/empaquetar.sh 2
bash paquete.sh device/xiaomi/miatoll
FIRMWARE=... SENSORES=... LLAVE_PUB=... bash imagen/construir.sh
GESTOR=~/imagen/BOOTAA64.EFI bash imagen/particiones.sh ../../salida/limpia
LLAVE=... REVISA=imagen/revisar.sh bash imagen/emular.sh ../../salida/limpia
```

Con `LLAVE_PUB` la imagen es **de desarrollo**: abre SSH por USB con esa llave. No se publica. El firmware se extrae del propio teléfono y tampoco se publica.

Nunca se guardan aquí firmware, llaves, imágenes ni paquetes compilados. Licencia: GPL-3.0-or-later.
