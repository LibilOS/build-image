#!/usr/bin/python3
"""Mide si el GPS encuentra satélites y posición, hablando con el motor del módem (QMI LOC por QRTR). Como root.
Anota estados, cuántos satélites y con qué fuerza; nunca la posición."""
import collections, os, re, select, signal, socket, struct, subprocess, sys, time
R = "/run/libilos-gps/registro"; DURA = 15 * 60; t0 = time.monotonic(); LOC = 16
os.environ["LC_ALL"] = "C"
NOMBRES = {0x24: "posición", 0x25: "satélites", 0x26: "nmea", 0x28: "pide hora", 0x29: "pide órbitas", 0x2A: "pide posición", 0x2B: "motor", 0x2C: "sesión", 0x2D: "pide wifi", 0x2E: "sensores", 0x2F: "sincroniza hora"}
def nota(x):
    with open(R, "a") as f: f.write(f"{time.monotonic() - t0:5.0f} s  {x}\n")
def aviso(x):
    subprocess.run(["setpriv", "--reuid=10000", "--regid=10000", "--init-groups", "env", "DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/10000/bus", "gdbus", "call", "--session", "-d", "org.freedesktop.Notifications", "-o", "/org/freedesktop/Notifications", "-m", "org.freedesktop.Notifications.Notify", "GPS", "0", "", "Prueba del GPS", x, "[]", "{}", "10000"], capture_output=True, timeout=10)
def fin(*_): raise SystemExit
def solo_en_memoria():
    """El módem guarda el bloqueo en su almacén. Solo se toca si rmtfs corre con -r, que no escribe en las particiones."""
    for p in filter(str.isdigit, os.listdir("/proc")):
        try: c = open(f"/proc/{p}/cmdline").read().split("\0")
        except OSError: continue
        if os.path.basename(c[0]) == "rmtfs": return "-r" in c
    return False
def tlv(k, b): return struct.pack("<BH", k, len(b)) + b
def u32(k, v): return tlv(k, struct.pack("<I", v))
def leer_tlv(d):
    r = {}
    while len(d) >= 3:
        k, l = struct.unpack("<BH", d[:3]); r[k] = d[3:3 + l]; d = d[3 + l:]
    return r
def sats(t):
    """[(sistema, estado, fuerza)] de la indicación de satélites; 28 bytes por satélite."""
    b = t.get(0x10, b""); n = b[0] if b else 0; r = []
    for i in range(n):
        x = b[1 + 28 * i:29 + 28 * i]
        if len(x) < 28: break
        ok, sis, _id, _salud, est, _nav, _el, _az, snr = struct.unpack("<IIHBIBfff", x); r.append((sis if ok & 1 else 0, est if ok & 8 else 0, snr if ok & 0x80 else 0.0))
    return r
class Loc:
    def __init__(self):
        s = socket.socket(socket.AF_QIPCRTR, socket.SOCK_DGRAM); s.settimeout(3); nodo = s.getsockname()[0]; self.d = None
        s.sendto(struct.pack("<5I", 10, LOC, 0, 0, 0), (nodo, 0xFFFFFFFE))
        while True:
            c, sv, _i, n, p = struct.unpack("<5I", s.recv(64)[:20])
            if c == 4 and sv == 0: break
            if c == 4 and sv == LOC and self.d is None: self.d = (n, p)
        s.close(); self.s = socket.socket(socket.AF_QIPCRTR, socket.SOCK_DGRAM); self.t = 0; self.cola = collections.deque()
    def recibe(self, espera):
        if not select.select([self.s], [], [], max(0, espera))[0]: return None
        d = self.s.recv(65536)
        if len(d) < 7: return None
        f, t, m, n = struct.unpack("<BHHH", d[:7]); return f, t, m, leer_tlv(d[7:7 + n])
    def pide(self, que, msg, datos=b"", ind=False):
        """Envía y anota el resultado. Con `ind`, espera también la confirmación que llega aparte."""
        self.t += 1; self.s.sendto(struct.pack("<BHHH", 0, self.t, msg, len(datos)) + datos, self.d); hasta = time.monotonic() + 6; res = None
        while time.monotonic() < hasta:
            x = self.recibe(hasta - time.monotonic())
            if not x: break
            f, t, m, v = x
            if f == 2 and t == self.t:
                a, e = struct.unpack("<HH", v.get(2, b"\0\0\0\0")[:4]); res = "bien" if a == 0 else f"error {e}"
                if a or not ind: break
            elif f == 4 and m == msg and ind:
                e = int.from_bytes(v.get(1, b""), "little"); res = ("bien" if e == 0 else f"estado {e}") + (f", valor {int.from_bytes(v[0x10], 'little')}" if 0x10 in v else ""); break
            else: self.cola.append(x)
        nota(f"{que}: {res or 'sin respuesta'}"); return bool(res) and res.startswith("bien")
    def hora(self): return self.pide("dar la hora", 0x38, tlv(1, struct.pack("<Q", int(time.time() * 1000))) + u32(2, 1000), True)
def main():
    signal.signal(signal.SIGTERM, fin); open(R, "w").close(); os.chmod(R, 0o644); q = None; primero = None; dicho = False
    # ModemManager no debe tener el GPS a la vez.
    subprocess.run(["mmcli", "-m", "any", "--location-disable-gps-nmea"], capture_output=True, timeout=30)
    try:
        q = Loc(); nota(f"servicio de ubicación: {'sí' if q.d else 'NO EXISTE'}")
        if not q.d: return
        if not solo_en_memoria(): nota("rmtfs escribiría en las particiones del módem: no toco nada"); return
        q.pide("escuchar avisos", 0x21, tlv(1, struct.pack("<Q", 0x7FF & ~8)))
        q.pide("bloqueo actual", 0x3B, ind=True); q.pide("quitar bloqueo", 0x3A, u32(1, 1), True); q.pide("bloqueo después", 0x3B, ind=True)
        q.pide("modo", 0x4B, ind=True); q.pide("mensajes nmea", 0x3E, u32(1, 0x1F), True); q.hora()
        empezar = tlv(1, b"\1") + u32(0x10, 1) + u32(0x11, 3) + u32(0x12, 1) + u32(0x13, 1000)
        if not q.pide("empezar", 0x22, empezar): nota("RECHAZADO"); return
        cuenta = collections.Counter(); antes = ""; prox = time.monotonic() + 15; reinicio = False; t1 = time.monotonic()
        while time.monotonic() - t0 < DURA:
            x = q.cola.popleft() if q.cola else q.recibe(1)
            if x and x[0] == 4:
                _, _, m, v = x; cuenta[NOMBRES.get(m, hex(m))] += 1; e = int.from_bytes(v.get(1, b""), "little")
                if m == 0x2B: nota(f"motor {'encendido' if e == 1 else 'apagado' if e == 2 else e}")
                elif m == 0x2C: nota(f"sesión {'empezada' if e == 1 else 'terminada' if e == 2 else e}")
                elif m == 0x28 and cuenta["pide hora"] < 4: nota("pide la hora"); q.hora()
                elif m in (0x29, 0x2A) and cuenta[NOMBRES[m]] == 1: nota(NOMBRES[m] + " de ayuda (no se da)")
                elif m == 0x25:
                    s = sats(v); f = [z[2] for z in s if z[2] > 0]; c = f"satélites: {len(s)} en lista, se oyen {len(f)}, siguiendo {sum(z[1] == 3 for z in s)}, fuerza mayor {max(f, default=0):.0f}"
                    if c != antes and (time.monotonic() > prox - 12 or not antes): nota(c); antes = c
                elif m == 0x24 and e == 0 and 0x10 in v and 0x11 in v and primero is None:
                    primero = time.monotonic() - t1; r = struct.unpack("<f", v[0x12])[0] if 0x12 in v else 0; nota(f"PRIMERA POSICIÓN a los {primero:.0f} s, error {r:.0f} m"); aviso(f"Encontró la posición en {primero:.0f} segundos.")
            if not dicho and (cuenta["satélites"] or cuenta["nmea"]): nota("LLEGAN DATOS"); dicho = True
            if time.monotonic() > prox: nota("recibido: " + (", ".join(f"{k} {n}" for k, n in cuenta.items()) or "nada")); prox += 30
            if not dicho and not reinicio and time.monotonic() - t1 > 25:
                reinicio = True; nota("sin datos: se repite el encendido"); q.pide("parar", 0x23, tlv(1, b"\1")); q.hora(); q.pide("empezar", 0x22, empezar)
            if not dicho and time.monotonic() - t1 > 70: nota("SIN DATOS"); break
            if primero is not None and time.monotonic() - t1 > primero + 60: break
    finally:
        if q and q.d:
            try: q.pide("parar", 0x23, tlv(1, b"\1"))
            except OSError: pass
        nota("GPS apagado. " + ("Con posición." if primero is not None else "Sin posición."))
        if primero is None and time.monotonic() - t0 > 120: aviso("Terminó sin encontrar la posición.")
if __name__ == "__main__": main()
