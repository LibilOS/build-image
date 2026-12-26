# LibilOS: construcción

Todo se ejecuta en la máquina virtual Linux, salvo `telefono/`.

| Guion | Qué hace |
|---|---|
| `entorno.sh` | Prepara la raíz Debian donde se compila |
| `paquete.sh REPOSITORIO` | Compila, prueba y deja el `.deb` en `salida/` |
| `reunir.sh NOMBRE PAQUETES` | Arma una carpeta que se instala sin Internet y la prueba |
| `kernel/` | Configuración y compilación de Linux |
| `imagen/` | Crea la raíz Debian completa y la ensambla |
| `telefono/` | Instaladores que corren en el teléfono |

**Estado:** `paquete.sh` y `reunir.sh` están probados. Los guiones de `imagen/` y `kernel/` se adaptaron a esta estructura y **no se han vuelto a ejecutar**.

Nunca se guardan aquí firmware, llaves, imágenes ni paquetes compilados. Licencia: GPL-3.0-or-later.
