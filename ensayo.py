"""Ayudas para los recorridos de las apps: abrir, tocar por texto, escribir, comprobar y fotografiar."""
import json, os, socket, subprocess, sys, time
E = os.environ['E']; OBJ = '/obra/objetivo/' + os.environ.get('PERFIL', 'debug') + '/'; Z = E + '/zocalo'; fallos = []; p = None; reg = None
CFG = os.path.expanduser('~/.config/libilos/shell.json')
def abrir(*args, env=None, espera=2.0):
    global p, reg
    e = dict(os.environ, LIBILOS_PRUEBA=Z, **(env or {})); f = E + '/app/app.json'; a = json.load(open(f)) if os.path.exists(f) else {}; n = a.get('nucleo', ''); nativa(a.get('binario'))
    if n: e['LIBILOS_NUCLEO'] = OBJ + os.path.basename(n)
    if os.path.exists(Z): os.remove(Z)
    reg = open(E + '/app.log', 'a'); p = subprocess.Popen([OBJ + os.path.basename(a['binario']), *args] if a.get('binario') else ['/obra/kit/libilos-app', E + '/app', *args] if os.path.exists(f) else ['/obra/shell/libilos-shell', *args], env=e, stderr=reg, stdout=reg)
    for _ in range(80):
        if os.path.exists(Z) or p.poll() is not None: break
        time.sleep(.1)
    time.sleep(espera)
class Raton:
    """Ratón virtual (wlr-virtual-pointer), hablado directamente sobre el zócalo de Wayland."""
    def __init__(s, ancho=405, alto=810):
        import struct; s.st = struct; s.t = (ancho, alto); s.c = socket.socket(socket.AF_UNIX); s.c.connect(os.environ['XDG_RUNTIME_DIR'] + '/' + os.environ['WAYLAND_DISPLAY']); s.c.settimeout(3)
        s.m(1, 1, 2); s.m(1, 0, 3); b = b''; n = None
        while True:
            b += s.c.recv(65536)
            while len(b) >= 8:
                o, x = struct.unpack_from('=II', b); z = x >> 16
                if len(b) < z: break
                q, b = b[8:z], b[z:]
                if o == 2 and b'zwlr_virtual_pointer_manager_v1' in q: n = struct.unpack_from('=I', q)[0]
                if o == 3:
                    i = b'zwlr_virtual_pointer_manager_v1\0'; s.c.sendall(struct.pack('=IIII', 2, (8 + 4 + 4 + len(i) + 8) << 16, n, len(i)) + i + struct.pack('=II', 1, 4)); s.m(4, 0, 0, 5); time.sleep(.2); return
    def m(s, o, k, *a): s.c.sendall(s.st.pack('=II%dI' % len(a), o, (8 + 4 * len(a)) << 16 | k, *a))
    def ya(s): return int(time.monotonic() * 1000) & 0xffffffff
    def ir(s, x, y): s.m(5, 1, s.ya(), int(x), int(y), *s.t); s.m(5, 4)
    def boton(s, v): s.m(5, 2, s.ya(), 272, v); s.m(5, 4)
def nativa(b):
    """Las apps con su propio binario (GTK) reciben el ratón y el teclado del compositor."""
    if not b: return
    import glob; os.environ['SWAYSOCK'] = glob.glob(os.environ['XDG_RUNTIME_DIR'] + '/sway-ipc.*')[0]; g = globals(); f = os.path.expanduser('~/.local/share/fonts')
    if not os.path.exists(f): os.makedirs(os.path.dirname(f), exist_ok=True); os.symlink('/usr/share/libilos/kit/fuentes', f)
    r = Raton()
    def raton(x, y, ms=40): r.ir(x, y); time.sleep(.05); r.boton(1); time.sleep(ms / 1000); r.boton(0)
    def toca(t, n=None, fin=40, e=.45):
        for _ in range(15):
            l = pide(lee=True).get('puntos', []); q = [x for x in l if x[0].lower() == t.lower()] or [x for x in l if t.lower() in x[0].lower()]
            if q: break
            time.sleep(.2)
        else: fallos.append(f'toca: no está «{t}»'); print('  FALLA', fallos[-1], [x[0] for x in l][:30]); return
        raton(*q[n if n is not None else -1][1:], fin); time.sleep(e)
    def escribe(t, e=.35): subprocess.run(['wtype', '-s', '120', '-k', 'Shift_L', '-s', '60', '-d', '8', t]); time.sleep(e)
    def tecla(t, e=.3): subprocess.run(['wtype', '-k', t]); time.sleep(e)
    g.update(toca=toca, escribe=escribe, tecla=tecla, punto=lambda x, y, e=.4: (raton(x, y), time.sleep(e)), nativas=dict(toca=toca, escribe=escribe, tecla=tecla))
def sistema():
    """Deja a la vista de la Shell las apps del repositorio, sin instalarlas."""
    import glob, shutil
    os.makedirs(E + '/datos/applications', exist_ok=True); os.makedirs(E + '/bin', exist_ok=True)
    for f in glob.glob('/trabajo/libilos/apps/*/datos/*.desktop'): shutil.copy(f, E + '/datos/applications/')
    b = E + '/bin/libilos-app'; open(b, 'w').write('#!/bin/bash\nn=$(basename "$1"); d=/trabajo/libilos/apps/$n; shift\nk=$(python3 -c "import json,os;print(os.path.basename(json.load(open(\'$d/app.json\')).get(\'nucleo\',\'\')))"); [ -n "$k" ] && export LIBILOS_NUCLEO=' + OBJ + '$k\nunset LIBILOS_PRUEBA; exec /obra/kit/libilos-app "$d" "$@"\n'); os.chmod(b, 0o755)
    os.environ.update(PATH=E + '/bin:' + os.environ['PATH'], XDG_DATA_DIRS=E + '/datos', LIBILOS_BASE='debian', LIBILOS_BLOQUEO='1', STATE_DIRECTORY=E + '/clave', LIBILOS_CLAVE_ZOCALO=E + '/clave/zocalo')
    C = os.path.expanduser('~/.config/libilos/shell.json'); os.makedirs(os.path.dirname(C), exist_ok=True); os.path.exists(C) or json.dump({} if os.environ.get('LIBILOS_NUEVO') else {'iniciado': 'si'}, open(C, 'w'))
    os.makedirs(E + '/clave', exist_ok=True); subprocess.Popen([OBJ + 'libilos-clave'], stdout=open(E + '/app.log', 'a'), stderr=subprocess.STDOUT); time.sleep(.6)
def cerrar():
    p.terminate()
    try: p.wait(4)
    except Exception: p.kill()
def pide(**m):
    s = socket.socket(socket.AF_UNIX); s.settimeout(8)
    try:
        s.connect(Z); s.sendall((json.dumps(m) + '\n').encode()); return json.loads(s.makefile().readline() or '{}')
    except Exception as x: return {'error': repr(x)}
    finally: s.close()
def _ver(r, que):
    if 'ConnectionRefused' in str(r.get('error')) or p.poll() is not None: fallos.append('la app se cerró'); print('  FALLA la app se cerró en', que, p.poll(), r); fin()
    if 'error' in r: fallos.append(f'{que}: {r["error"]}'); print('  FALLA', fallos[-1])
    return r
def toca(t, n=None, fin=40, e=.45):
    m = {'toca': t, 'fin': fin}
    if n is not None: m['n'] = n
    r = _ver(pide(**m), 'toca'); time.sleep(e + fin / 1000); return r
def larga(t, n=None, e=.4): return toca(t, n, 950, e)
def punto(x, y, e=.4): pide(p=[[x, y]]); time.sleep(e)
def arrastra(a, b, pasos=12, ms=16, e=.7): pide(p=[[a[0] + (b[0]-a[0])*i/pasos, a[1] + (b[1]-a[1])*i/pasos] for i in range(pasos+1)], ms=ms); time.sleep(e + pasos*ms/1000)
def escribe(t, e=.35): _ver(pide(escribe=t), 'escribe'); time.sleep(e)
def teclas(t, e=.12):
    """Escribe con el teclado en pantalla de la Shell."""
    for c in t: toca('Espacio' if c == ' ' else c, e=e)
    time.sleep(.2)
def avisa(app, ide, titulo, cuerpo, *acciones):
    import dbus
    o = dbus.Interface(dbus.SessionBus().get_object('org.freedesktop.Notifications', '/org/freedesktop/Notifications'), 'org.freedesktop.Notifications')
    r = o.Notify(app, dbus.UInt32(0), '', titulo, cuerpo, dbus.Array(acciones, signature='s'), dbus.Dictionary({'desktop-entry': ide}, signature='sv'), -1); time.sleep(.8); return r
def tecla(n, e=.3): pide(tecla=n); time.sleep(e)
def evento(**m): pide(**m); time.sleep(.3)
def textos(): return pide(lee=True).get('textos', [])
def ve(*ts, espera=3):
    for t in ts:
        for _ in range(int(espera * 5) + 1):
            l = textos()
            if any(t.lower() in x.lower() for x in l): break
            time.sleep(.2)
        else: fallos.append(f'no se ve «{t}» en {l[:30]}'); print('  FALLA', fallos[-1])
def nove(t):
    if any(t.lower() in x.lower() for x in textos()): fallos.append(f'sobra «{t}»'); print('  FALLA', fallos[-1])
def igual(a, b, q=''):
    if a != b: fallos.append(f'{q}: {a!r} != {b!r}'); print('  FALLA', fallos[-1])
def foto(n):
    subprocess.run(['grim', '-s', '1', f'{E}/fotos/{n}.png']); r = pide(lee=True).get('revisar')
    if r: print('  revisar', n, r[:6])
def tema(**v):
    os.makedirs(os.path.dirname(CFG), exist_ok=True); open(CFG + '.t', 'w').write(json.dumps(v)); os.rename(CFG + '.t', CFG); time.sleep(.6)
def variantes(n):
    """La misma pantalla en oscuro, con letra enorme y con contraste alto."""
    for k, v in {'oscuro': dict(modo='oscuro'), 'enorme': dict(texto='enorme'), 'alto': dict(contraste='si')}.items(): tema(**v); foto(f'{n}-{k}')
    tema()
def sonido():
    """Audio simulado: una salida que nadie oye y un micrófono que recibe un tono."""
    for x in ('pipewire', 'wireplumber', 'pipewire-pulse'): subprocess.Popen([x], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL); time.sleep(.5)
    time.sleep(1)
    for a in (['module-null-sink', 'sink_name=salida'], ['module-null-sink', 'sink_name=boca'], ['module-remap-source', 'master=boca.monitor', 'source_name=microfono']): subprocess.run(['pactl', 'load-module', *a], stdout=subprocess.DEVNULL)
    subprocess.run(['pactl', 'set-default-sink', 'salida']); subprocess.run(['pactl', 'set-default-source', 'microfono'])
    subprocess.Popen(['gst-launch-1.0', '-q', 'audiotestsrc', 'freq=330', 'volume=0.3', '!', 'pulsesink', 'device=boca'], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL); time.sleep(1)
def cerrada(): return p.poll()
def fin():
    try: cerrar()
    except Exception: pass
    l = [x for x in open(E + '/app.log') if x.strip() and not any(k in x for k in ('XDG_', 'propagateSizeHints', 'Could not register app ID', 'qt.qpa', 'libva', 'MESA', 'vulkan', 'dconf', 'qt.multimedia', 'mp3float', 'device pixel ratio'))]
    for x in list(dict.fromkeys(x[:220] for x in l))[:15]: print('  registro:', x.rstrip())
    print(f'{os.environ["APP"]}: {"BIEN" if not fallos else str(len(fallos)) + " FALLOS"}'); sys.exit(1 if fallos else 0)
