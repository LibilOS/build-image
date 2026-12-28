# Genera los ajustes de libcamera 0.8 (softisp) de cada sensor desde la calibración del firmware (tuned.py).
# Uso: ajustes-color.py carpeta-tuned salida [módulo del s5kgw1: ofilm|sunny]
import sys,struct; sys.path.insert(0,__file__.rsplit('/',1)[0])
from tuned import T
f=lambda d:struct.unpack(f'<{len(d)//4}f',d[:len(d)//4*4])
D,S=sys.argv[1:3]; gw=(sys.argv[3:]+['sunny'])[0]
CT=[2300,2856,4000,5000,6500,7500]
def lente(t,quiere):
    # Tablas de 17x13 por luz, con hueco cada 222; se elige la de luz normal con temperaturas, o la única
    mejor=None
    for x in t.e:
        if x[1]!='mod_lsc34_cct_data': continue
        d=t.d(x); n=max(1,round(len(d)/3568)); k=len(d)//n; r=[]
        for i in range(n):
            g=f(d[i*k:(i+1)*k]); c=[g[4+222*j:4+222*j+221] for j in range(4)]
            r.append((g[0],g[2],c[0],[(a+b)/2 for a,b in zip(c[1],c[2])],c[3]))
        if max(r[0][3])<1.05: continue
        if mejor is None or len(r)>len(mejor): mejor=r
    return mejor
def a17(t): # 13 filas a 17
    r=[]
    for j in range(17):
        p=j*12/16; a=min(int(p),11); q=p-a; r+=[t[a*17+i]*(1-q)+t[(a+1)*17+i]*q for i in range(17)]
    return r
def tabla(r,g,b):
    r,g,b=map(a17,(r,g,b)); m=min(g); o=[[],[],[]]
    for x,y,z in zip(r,g,b):
        # El tono de los bordes se corrige entero; el oscurecimiento, en parte, para no llenar las esquinas de ruido
        l=(y/m)**.6
        for q,w in zip(o,(x/y*(m/min(r)),1,z/y*(m/min(b)))): q.append(min(255,round(64*l*w)))
    k=min(min(q) for q in o); return [[min(255,round(v*64/k)) if k>64 else v for v in q] for q in o]
def ccms(t):
    # Interior con poca o media luz: el juego con más temperaturas
    l=[x for x in t.e if x[1]=='mod_cc13_cct_data']; x=max(l[:5],key=lambda x:x[5]); v=f(t.d(x)); r=[]
    for i in range(0,len(v)-17,18):
        lo,hi=v[i],v[i+2]; lo=max(lo,2000); hi=min(hi,7500); r.append((round((lo+hi)/2),v[i+4:i+13]))
    return r
def bloque(t,m): # lo primero de ese módulo, que es lo de uso normal: del primer 'drc' al siguiente
    l=sorted(x for x in t.e if x[1].startswith('mod_'+m)); q=[i for i,x in enumerate(l) if 'drc' in x[1]]+[len(l)]; return l[q[0]:q[1]]
def tono(t):
    # Curva de tonos y refuerzo de croma para luz de interior (la segunda zona)
    c=f(t.d([x for x in bloque(t,'gamma15') if 'channel' in x[1]][1])); k=c.index(max(c[:259])); c=[c[max(0,k-256+i)] if k-256+i>=0 else 0 for i in range(257)]
    z=[x for x in bloque(t,'cv12') if 'cct' in x[1]][1]; v=f(t.d(z)); r=[]
    for i in range(0,len(v)-31,32):
        ap,am,bp,bm,cp,cm,dp,dm=v[i+12:i+28:2]; r.append((round((max(v[i],2000)+min(v[i+2],7500))/2),2*ap,2*am,2*cp,2*cm))
    return c,r
cab=[]
for s,arch in (('s5kgw1',gw+'_s5kgw1'),('ov8856','ofilm_ov8856'),('s5k5e9','ofilm_s5k5e9'),('ov16a1q','ofilm_ov16a1q')):
    t=T(f'{D}/{arch}.bin'); v=f(t.d([x for x in t.e if x[1]=='refPtV1'][0]))[12:52:2]; p=list(zip(v[::2],v[1::2]))
    tl=p[6] if p[6][0]>p[4][0] else p[5]
    ref=dict(zip(CT,(p[8],p[7],tl,p[3],p[2],p[1])))
    if ref[6500][1]>ref[7500][1]: ref[6500]=(ref[6500][0],(ref[5000][1]+ref[7500][1])/2) # en el s5k5e9 viene al revés: la curva debe ser continua
    o=[f'# Generado por ajustes-color.py con la calibración de fábrica de este sensor ({arch}). Negro medido en el teléfono: 64 de 1023.','%YAML 1.1','---','version: 1','algorithms:','  - BlackLevel:','      blackLevel: 4096','  - Awb:','      algorithm: bayes','      AwbMode:','        Auto:','          lo: 2300','          hi: 7500','      priors:','        - lux: 0','          ct: [ 2000, 13000 ]','          probability: [ 1.0, 1.0 ]','      colourGains:']
    o+=[x for c,(r,b) in ref.items() for x in (f'        - ct: {c}',f'          gains: [ {1/r:.4f}, {1/b:.4f} ]')]
    o+=['  - Ccm:','      ccms:']
    for c,m in ccms(t): o+=[f'        - ct: {c}','          ccm: [ '+', '.join(f'{a:.4f}' for a in m)+' ]']
    l=lente(t,1); o+=['  - Lsc:','      type: table','      sets:']
    for lo,hi,r,g,b in l:
        c=5000 if len(l)==1 else round((max(lo,2000)+min(hi,7000))/2); q=tabla(r,g,b); print(s,'lente',c,'esquina',[x[0] for x in q],'centro',[x[8*17+8] for x in q],'máx',[max(x) for x in q])
        o+=[f'        - ct: {c}']+[f'          {n}: [ {", ".join(map(str,x))} ]' for n,x in zip('rgb',q)]
    c,cr=tono(t); cab.append(f'    {{"{s}", {{{", ".join(str(round(x)) for x in c)}}}, {{'+', '.join('{%d, %.2ff, %.2ff, %.2ff, %.2ff}'%x for x in cr)+'}},')
    o+=['  - Adjust:','  - Agc:','...']; open(f'{S}/{s}.yaml','w').write('\n'.join(o)+'\n')
    print(s,{k:(round(a,3),round(b,3)) for k,(a,b) in ref.items()},[(c,[round(a,2) for a in m],round(sum(m[:3]),2)) for c,m in ccms(t)])
# Lo que libcamera no sabe aplicar lo aplica la app (nativo/tono.h)
open(f'{S}/tono-datos.h','w').write('''// Generado por ajustes-color.py con la calibración de fábrica: curva de tonos (0 a 1023, entrada lineal en 256 pasos)
// y fuerza del croma por temperatura (azul, amarillo, rojo, verde; 1 es neutro).
#pragma once
#include <vector>
struct DatosTono { const char *sensor; short curva[257]; struct Croma { int ct; float azul, amarillo, rojo, verde; }; std::vector<Croma> croma; };
inline const std::vector<DatosTono> TONOS = {
'''+'\n'.join(cab)+'\n};\n')
