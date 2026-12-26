#!/usr/bin/python3
"""Mide si el GPS encuentra satélites y posición. Como root. Anota cuántos y con qué fuerza; nunca la posición."""
import os, re, signal, subprocess, sys, time
R = "/run/libilos-gps/registro"; DURA = 15 * 60; t0 = time.monotonic()
os.environ["LC_ALL"] = "C"
def mm(*a): r = subprocess.run(["mmcli", "-m", "any", *a], capture_output=True, text=True, timeout=30); return r.returncode, (r.stdout + r.stderr).strip()
def nota(x):
    with open(R, "a") as f: f.write(f"{time.monotonic() - t0:5.0f} s  {x}\n")
def aviso(x):
    # La demo muestra el aviso y vibra: así se sabe sin mirar la Mac.
    subprocess.run(["setpriv", "--reuid=10000", "--regid=10000", "--init-groups", "env", "DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/10000/bus", "gdbus", "call", "--session", "-d", "org.freedesktop.Notifications", "-o", "/org/freedesktop/Notifications", "-m", "org.freedesktop.Notifications.Notify", "GPS", "0", "", "Prueba del GPS", x, "[]", "{}", "10000"], capture_output=True, timeout=10)
def lee(t):
    """Satélites por sistema, los que se oyen, su fuerza, y si hay posición."""
    ven, sn, usa, fijo, hdop = {}, [], 0, False, None
    for l in re.findall(r"\$(G[A-Z]|P)([A-Z]+),([^*\r\n]*)\*", t):
        s, k, c = l[0], l[1], l[2].split(",")
        if k == "GSV" and len(c) > 2:
            ven[s] = int(c[2] or 0); sn += [int(x) for x in c[6::4] if x.isdigit() and int(x) > 0]
        elif k == "GGA" and len(c) > 7:
            fijo = c[5] not in ("", "0"); usa = int(c[6] or 0); hdop = c[7] or None
    return ven, sn, usa, fijo, hdop
def fin(*_): raise SystemExit
def main():
    signal.signal(signal.SIGTERM, fin); open(R, "w").close(); os.chmod(R, 0o644)
    antes = mm("--location-status")[1]; ritmo = re.search(r"refresh rate: (\d+)", antes); primero = None; ultimo = ""
    try:
        nota("ritmo: %s" % (mm("--location-set-gps-refresh-rate=1")[1] or "?")); c, m = mm("--location-enable-gps-nmea"); nota("encender: " + m)
        if c: return
        while time.monotonic() - t0 < DURA:
            c, m = mm("--location-get")
            if c: nota("no responde: " + m[:160]); time.sleep(5); continue
            ven, sn, usa, fijo, hdop = lee(m); tipos = sorted(set(re.findall(r"\$([A-Z]{4,6}),", m)))
            x = f"a la vista {ven or 0}, se oyen {len(sn)}, fuerza mayor {max(sn, default=0)}, usados {usa}, posición {'SÍ' if fijo else 'no'}" + (f", hdop {hdop}" if fijo else "") + (f", mensajes {' '.join(tipos) or 'ninguno'}" if not ultimo else "")
            if x != ultimo or not ultimo: nota(x); ultimo = x
            if fijo and primero is None:
                primero = time.monotonic() - t0; nota(f"PRIMERA POSICIÓN a los {primero:.0f} s"); aviso(f"Encontró la posición en {primero:.0f} segundos.")
            if primero is not None and time.monotonic() - t0 > primero + 90: break
            time.sleep(3)
    finally:
        mm("--location-disable-gps-nmea"); mm("--location-set-gps-refresh-rate=" + (ritmo.group(1) if ritmo else "30"))
        nota("GPS apagado. " + ("Con posición." if primero is not None else "Sin posición."))
        if primero is None: aviso("Terminó sin encontrar la posición.")
if __name__ == "__main__": main()
