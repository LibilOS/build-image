# Calibración de cámara del firmware (com.qti.tuned.*.bin): sigue cada módulo hasta sus datos. Uso: tuned.py archivo módulo [veces]
import struct,sys
class T:
    def __init__(s,f):
        s.b=b=open(f,'rb').read(); s.sec={}
        for i in range(struct.unpack_from('<I',b,0x9c)[0]):
            t,o,z=struct.unpack_from('<3Q',b,0xa0+i*24); s.sec[t]=(o,z)
        s.D=s.sec[1][0]; o,z=s.sec[0]; s.e=[]; s.id={}
        for p in range(o,o+z-71,72):
            i=struct.unpack_from('<Q',b,p)[0]; n=b[p+8:p+40].split(b'\0')[0].decode('latin1'); v,m,q,t=struct.unpack_from('<4Q',b,p+40)
            s.e.append((i,n,v,m,q&0xffffffff,t)); s.id.setdefault(i,s.e[-1])
    def d(s,x): return s.b[s.D+x[4]:s.D+x[4]+x[5]]
def v(w):
    u=struct.unpack('<I',w)[0]; f=struct.unpack('<f',w)[0]
    return f'{f:.4g}' if 1e-5<abs(f)<1e7 else str(u)
def pinta(t,x,h=0,mx=1200):
    d=t.d(x); print('  '*h,x[0],x[1],'tam',x[5],':',' '.join(v(d[i:i+4]) for i in range(0,min(len(d)-3,mx),4)))
if __name__=='__main__':
    t=T(sys.argv[1]); print(len(t.e),t.sec)
    k=int(sys.argv[3]) if len(sys.argv)>3 else 1
    for x in [x for x in t.e if x[1]==sys.argv[2]][:k]:
        pinta(t,x); vis={x[0]}; cola=[(x,1)]
        while cola:
            y,h=cola.pop(0); d=t.d(y)
            for i in range(0,len(d)-7,8):
                q=struct.unpack_from('<Q',d,i)[0]; 
                if q in t.id and q not in vis and t.id[q][1].startswith('mod_'+sys.argv[2].split('_')[0]): vis.add(q); pinta(t,t.id[q],h,500); cola.append((t.id[q],h+1))
