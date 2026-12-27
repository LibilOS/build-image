#!/usr/bin/env python3
"""Enciende el NFC un minuto y dice qué tipo de etiqueta o tarjeta se acerca. No lee ni guarda su contenido ni su número."""
import os, socket, struct, sys, time

DURA = int(sys.argv[1]) if len(sys.argv) > 1 else 60
TIPOS = [(1, 'Jewel (tipo 1)'), (2, 'NTAG o Mifare (tipo 2)'), (3, 'FeliCa (tipo 3)'), (4, 'ISO 14443-A (tipo 4)'),
         (5, 'otro teléfono (NFC-DEP)'), (6, 'ISO 14443-B (tipo 4)'), (7, 'ISO 15693 (tipo 5)')]
# Órdenes y campos de linux/nfc.h
APARATO, ENCIENDE, APAGA, BUSCA, PARA, HALLADAS = 1, 2, 3, 6, 7, 8
A_INDICE, A_NOMBRE, A_PROTOCOLOS, A_ENCENDIDO = 1, 2, 3, 12
s = socket.socket(socket.AF_NETLINK, socket.SOCK_RAW, 16)
s.bind((0, 0)); s.settimeout(5)
turno = 0


def campo(k, v):
    return struct.pack('HH', len(v) + 4, k) + v + bytes(-len(v) % 4)


def u32(v):
    return struct.pack('I', v)


def campos(b):
    r = {}
    while len(b) >= 4:
        n, k = struct.unpack_from('HH', b)
        if n < 4:
            break
        r[k & 0x3fff] = b[4:n]; b = b[(n + 3) & ~3:]
    return r


def pide(familia, orden, datos=b'', lista=False):
    """Devuelve la lista de respuestas; lanza OSError si el kernel la rechaza."""
    global turno
    turno += 1
    c = struct.pack('BBH', orden, 1, 0) + datos
    s.send(struct.pack('IHHII', 16 + len(c), familia, 1 | (0x300 if lista else 4), turno, 0) + c)
    r = []
    while True:
        b = s.recv(65536)
        while len(b) >= 16:
            n, tipo, _, t, _ = struct.unpack_from('IHHII', b)
            c, b = b[16:n], b[(n + 3) & ~3:]
            if t != turno:
                continue
            if tipo == 2:
                e = -struct.unpack_from('i', c)[0]
                if e:
                    raise OSError(e, os.strerror(e))
                return r
            if tipo == 3:
                return r
            r.append(campos(c[4:]))


def num(b):
    return int.from_bytes(b, sys.byteorder)


try:
    F = struct.unpack('H', pide(16, 3, campo(2, b'nfc\0'))[0][1])[0]
    aparatos = pide(F, APARATO, lista=True)
except OSError as e:
    sys.exit(f'El NFC no está en este arranque: {e.strerror}')
if not aparatos:
    sys.exit('El kernel no encontró el chip NFC')
a = aparatos[0]; yo = campo(A_INDICE, a[A_INDICE]); sabe = num(a[A_PROTOCOLOS])
print('Chip:', a[A_NOMBRE].rstrip(b'\0').decode(), '| admite:', ', '.join(n for k, n in TIPOS if sabe >> k & 1), flush=True)


def apaga():
    # Hay que dejar de buscar antes de apagar; si no buscaba, el kernel lo rechaza y da igual.
    for orden in PARA, APAGA:
        try:
            pide(F, orden, yo)
        except OSError:
            pass


vistas = 0
apaga()
try:
    print(f'ACERCA LA ETIQUETA a la parte trasera. Busco durante {DURA} s.', flush=True)
    fin, ultima = time.time() + DURA, (0, 0)
    while time.time() < fin:
        pide(F, ENCIENDE, yo)
        pide(F, BUSCA, yo + campo(A_PROTOCOLOS, u32(sabe)))
        hay = []
        while not hay and time.time() < fin:
            time.sleep(0.2)
            hay = pide(F, HALLADAS, yo, lista=True)
        apaga()
        for h in hay:
            p = num(h[A_PROTOCOLOS])
            if p != ultima[0] or time.time() - ultima[1] > 3:
                vistas += 1
                print(f'{DURA - (fin - time.time()):4.0f} s  DETECTADA:', ', '.join(n for k, n in TIPOS if p >> k & 1) or hex(p), flush=True)
            ultima = (p, time.time())
        time.sleep(0.5)
except OSError as e:
    print('El chip rechazó la orden:', e.strerror)
finally:
    apaga()
print(f'LISTO: {vistas} detecciones. NFC apagado.')
