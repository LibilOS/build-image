import time,re,sys
def l(p):
    try: return open(p).read().strip()
    except Exception as e: return '?'
T='/sys/class/typec/port0'; P='/sys/class/power_supply/tcpm-source-psy-c440000.spmi:pmic@0:typec@1500/online'
def irq():
    r={}
    for x in open('/proc/interrupts'):
        m=re.match(r'\s*\d+:((?:\s+\d+)+)\s.*\b(cc-state-change|vbus-change|attach-detach|legacy-cable-detect|sig-tx|sig-rx|msg-tx-failed|msg-rx)$',x.rstrip())
        if m: r[m[2]]=sum(map(int,m[1].split()))
    return r
a=None; i=irq(); fin=time.time()+float(sys.argv[1]); hb=0
while time.time()<fin:
    v={'dato':l(T+'/data_role'),'energia':l(T+'/power_role'),'cable':l('/sys/class/typec/port0-partner/type'),'5v':l(P),'udc':l('/sys/class/udc/a600000.usb/state'),'rol':l('/sys/class/usb_role/a600000.usb-role-switch/role'),'port':l('/sys/class/net/usb0/carrier'),'err':l('/sys/class/net/usb0/statistics/tx_errors')+'/'+l('/sys/class/net/usb0/statistics/tx_dropped')}
    j=irq(); d={k:j[k]-i.get(k,0) for k in j if j[k]!=i.get(k,0)}
    if v!=a or d:
        print(time.strftime('%H:%M:%S'),{k:x for k,x in v.items() if not a or a[k]!=x},d,flush=True); a=v; i=j
    time.sleep(.2)
print(time.strftime('%H:%M:%S'),'fin',flush=True)
