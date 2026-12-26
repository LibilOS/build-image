"""Ayudas para los recorridos de las apps: abrir, tocar por texto, escribir, comprobar y fotografiar."""
import json, os, socket, subprocess, sys, time
E = os.environ['E']; OBJ = '/obra/objetivo/' + os.environ.get('PERFIL', 'debug') + '/'; Z = E + '/zocalo'; fallos = []; p = None; reg = None
CFG = os.path.expanduser('~/.config/libilos/shell.json')
def abrir(*args, env=None, espera=2.0):
    global p, reg
    e = dict(os.environ, LIBILOS_PRUEBA=Z, **(env or {})); n = json.load(open(E + '/app/app.json')).get('nucleo', '')
    if n: e['LIBILOS_NUCLEO'] = OBJ + os.path.basename(n)
    if os.path.exists(Z): os.remove(Z)
    reg = open(E + '/app.log', 'a'); p = subprocess.Popen(['/obra/kit/libilos-app', E + '/app', *args], env=e, stderr=reg, stdout=reg)
    for _ in range(80):
        if os.path.exists(Z) or p.poll() is not None: break
        time.sleep(.1)
    time.sleep(espera)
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
def fin():
    try: cerrar()
    except Exception: pass
    l = [x for x in open(E + '/app.log') if x.strip() and not any(k in x for k in ('XDG_', 'propagateSizeHints', 'Could not register app ID', 'qt.qpa', 'libva', 'MESA', 'vulkan', 'dconf'))]
    for x in list(dict.fromkeys(x[:220] for x in l))[:15]: print('  registro:', x.rstrip())
    print(f'{os.environ["APP"]}: {"BIEN" if not fallos else str(len(fallos)) + " FALLOS"}'); sys.exit(1 if fallos else 0)
