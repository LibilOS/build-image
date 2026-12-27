#!/usr/bin/env python3
"""ModemManager de mentira para ensayar sin teléfono: llamadas, SMS, señal y SIM. Usa el bus de la sesión.
Órdenes por D-Bus en org.libilos.ModemFalso: Entra(numero), Contesta(), Cuelga(), Recibe(numero, texto)."""
import dbus, dbus.service, datetime, sys
from dbus.mainloop.glib import DBusGMainLoop
from gi.repository import GLib
MM = 'org.freedesktop.ModemManager1'; R = '/org/freedesktop/ModemManager1'; M = MM + '.Modem'
DBusGMainLoop(set_as_default=True); bus = dbus.SessionBus(); nombre = dbus.service.BusName(MM, bus); n = {'c': 0, 's': 0}; objetos = {}
P = 'org.freedesktop.DBus.Properties'
class Cosa(dbus.service.Object):
    def __init__(self, ruta, props): self.p = props; self.ruta = ruta; objetos[ruta] = self; super().__init__(bus, ruta)
    @dbus.service.method(P, in_signature='ss', out_signature='v')
    def Get(self, i, k): return self.p[i][k]
    @dbus.service.method(P, in_signature='s', out_signature='a{sv}')
    def GetAll(self, i): return dbus.Dictionary(self.p.get(i, {}), signature='sv')
    @dbus.service.method(P, in_signature='ssv')
    def Set(self, i, k, v): self.pon(i, k, v)
    @dbus.service.signal(P, signature='sa{sv}as')
    def PropertiesChanged(self, i, c, inv): pass
    def pon(self, i, k, v): self.p[i][k] = v; self.PropertiesChanged(i, dbus.Dictionary({k: v}, signature='sv'), dbus.Array([], signature='s'))
class Raiz(dbus.service.Object):
    @dbus.service.method('org.freedesktop.DBus.ObjectManager', out_signature='a{oa{sa{sv}}}')
    def GetManagedObjects(self): return dbus.Dictionary({dbus.ObjectPath(modem.ruta): {i: dbus.Dictionary(v, signature='sv') for i, v in modem.p.items()}}, signature='oa{sa{sv}}')
class Llamada(Cosa):
    def __init__(self, num, entra, estado): n['c'] += 1; super().__init__(f'{R}/Call/{n["c"]}', {MM+'.Call': {'Number': num, 'Direction': dbus.Int32(1 if entra else 2), 'State': dbus.Int32(estado), 'StateReason': dbus.Int32(0)}})
    def e(self, x): self.pon(MM+'.Call', 'State', dbus.Int32(x)); return False
    @dbus.service.method(MM+'.Call')
    def Start(self): self.e(1); GLib.timeout_add(600, self.e, 2); GLib.timeout_add(1600, lambda: self.p[MM+'.Call']['State'] == 2 and self.e(4))
    @dbus.service.method(MM+'.Call')
    def Accept(self): self.e(4)
    @dbus.service.method(MM+'.Call')
    def Hangup(self): self.e(7)
    @dbus.service.method(MM+'.Call', in_signature='s')
    def SendDtmf(self, t): print('tono', t, flush=True)
class Sms(Cosa):
    def __init__(self, num, texto, estado, pdu): n['s'] += 1; super().__init__(f'{R}/SMS/{n["s"]}', {MM+'.Sms': {'Number': num, 'Text': texto, 'State': dbus.UInt32(estado), 'PduType': dbus.UInt32(pdu), 'Timestamp': datetime.datetime.now().astimezone().isoformat(timespec='seconds')[:-3]}})
    @dbus.service.method(MM+'.Sms')
    def Send(self):
        if self.p[MM+'.Sms']['Number'].endswith('0000'): raise dbus.DBusException('sin red', name=MM+'.Error.MobileEquipment.NoNetwork')
        self.pon(MM+'.Sms', 'State', dbus.UInt32(5)); print('enviado', self.p[MM+'.Sms']['Number'], self.p[MM+'.Sms']['Text'], flush=True)
class Modem(Cosa):
    def vivas(self): return [o for o in objetos.values() if isinstance(o, Llamada)]
    @dbus.service.method(M+'.Voice', out_signature='ao')
    def ListCalls(self): return dbus.Array([o.ruta for o in self.vivas()], signature='o')
    @dbus.service.method(M+'.Voice', in_signature='a{sv}', out_signature='o')
    def CreateCall(self, p): return Llamada(str(p['number']), False, 0).ruta
    @dbus.service.method(M+'.Voice', in_signature='o')
    def DeleteCall(self, r): objetos.pop(str(r)).remove_from_connection()
    @dbus.service.signal(M+'.Voice', signature='o')
    def CallAdded(self, r): pass
    @dbus.service.method(M+'.Messaging', out_signature='ao')
    def List(self): return dbus.Array([o.ruta for o in objetos.values() if isinstance(o, Sms)], signature='o')
    @dbus.service.method(M+'.Messaging', in_signature='a{sv}', out_signature='o')
    def Create(self, p): return Sms(str(p['number']), str(p['text']), 0, 2).ruta
    @dbus.service.method(M+'.Messaging', in_signature='o')
    def Delete(self, r): objetos.pop(str(r)).remove_from_connection()
    @dbus.service.signal(M+'.Messaging', signature='ob')
    def Added(self, r, recibido): pass
    @dbus.service.method('org.libilos.ModemFalso', in_signature='s')
    def Entra(self, num): l = Llamada(num, True, 3); self.CallAdded(l.ruta)
    @dbus.service.method('org.libilos.ModemFalso')
    def Contesta(self): [l.e(4) for l in self.vivas() if l.p[MM+'.Call']['State'] in (1, 2)]
    @dbus.service.method('org.libilos.ModemFalso')
    def Cuelga(self): [l.e(7) for l in self.vivas()]
    @dbus.service.method('org.libilos.ModemFalso', in_signature='ss')
    def Recibe(self, num, texto): self.Added(Sms(num, texto, 3, 1).ruta, True)
    @dbus.service.method(M+'.Modem3gpp', out_signature='aa{sv}', async_callbacks=('listo', 'mal'))
    def Scan(self, listo, mal):
        r = lambda c, l, e, t: dbus.Dictionary({'operator-code': c, 'operator-long': l, 'status': dbus.UInt32(e), 'access-technology': dbus.UInt32(t)}, signature='sv')
        GLib.timeout_add(1500, lambda: listo([r('00103', 'Cerrada', 3, 1 << 14), r('00101', 'Ensayo', 2, 1 << 14), r('00102', 'Vecina', 1, 1 << 14), r('00102', 'Vecina', 1, 1 << 5), r('00104', 'Falla', 1, 2)]))
    @dbus.service.method(M+'.Modem3gpp', in_signature='s')
    def Register(self, c):
        print('registra', c or 'auto', flush=True)
        if c == '00104': raise dbus.DBusException('no', name=MM+'.Error.MobileEquipment.NetworkNotAllowed')
        self.pon(M+'.Modem3gpp', 'OperatorCode', str(c) or '00101'); self.pon(M+'.Modem3gpp', 'OperatorName', 'Vecina' if c else 'Ensayo')
    @dbus.service.method(M, in_signature='u')
    def SetPrimarySimSlot(self, x): print('ranura', x, flush=True); self.pon(M, 'PrimarySimSlot', x); self.pon(M, 'Sim', dbus.ObjectPath(self.p[M]['SimSlots'][x - 1]))
    @dbus.service.method(M, in_signature='(uu)')
    def SetCurrentModes(self, x): print('modos', int(x[0]), int(x[1]), flush=True); self.pon(M, 'CurrentModes', dbus.Struct(x, signature='uu'))
    @dbus.service.method(M, in_signature='b')
    def Enable(self, si): self.pon(M, 'State', dbus.Int32(8 if si else 3))
raiz = Raiz(bus, R)
modem = Modem(R + '/Modem/0', {M: {'State': dbus.Int32(8), 'SignalQuality': dbus.Struct((dbus.UInt32(72), True), signature='ub'), 'AccessTechnologies': dbus.UInt32(1 << 14), 'Model': 'Módem de ensayo', 'Manufacturer': 'LibilOS', 'Revision': '1', 'EquipmentIdentifier': '000000000000000', 'OwnNumbers': dbus.Array(['+525500000000'], signature='s'), 'Sim': dbus.ObjectPath(R + '/SIM/0'), 'PrimarySimSlot': dbus.UInt32(1), 'SimSlots': dbus.Array([R + '/SIM/0', '/'], signature='o')},
    M+'.Modem3gpp': {'OperatorName': 'Ensayo', 'OperatorCode': '00101', 'RegistrationState': dbus.UInt32(1), 'Imei': '000000000000000'}, M+'.Voice': {}, M+'.Messaging': {'SupportedStorages': dbus.Array([], signature='u')}})
Cosa(R + '/SIM/0', {MM+'.Sim': {'SimIdentifier': '0000000000000000000', 'OperatorName': 'Ensayo', 'Imsi': '001010000000000', 'Active': True}})
u = dbus.UInt32; modem.p[M].update({'SupportedModes': dbus.Array([dbus.Struct((u(a), u(b)), signature='uu') for a, b in ((16, 0), (24, 16), (24, 8), (28, 8), (28, 16), (28, 4))], signature='(uu)'), 'CurrentModes': dbus.Struct((u(28), u(16)), signature='uu'), 'Bearers': dbus.Array([R + '/Bearer/1', R + '/Bearer/2'], signature='o')})
for i, (a, d) in enumerate((('ims', '10.0.0.2'), ('internet.ensayo', '10.20.30.40')), 1): Cosa(R + '/Bearer/%d' % i, {MM+'.Bearer': {'Connected': True, 'Interface': 'x%d' % i, 'Properties': dbus.Dictionary({'apn': a}, signature='sv'), 'Ip4Config': dbus.Dictionary({'address': d}, signature='sv')}})
if 'dos' in sys.argv: Cosa(R + '/SIM/1', {MM+'.Sim': {'SimIdentifier': '1', 'OperatorName': 'Segunda', 'Imsi': '001020000000000', 'Active': False}}); modem.p[M]['SimSlots'] = dbus.Array([R + '/SIM/0', R + '/SIM/1'], signature='o')
if 'error' in sys.argv: Cosa(R + '/SIM/9', dict(objetos[R + '/SIM/0'].p)); modem.p[M].update({'PrimarySimSlot': u(2), 'Sim': dbus.ObjectPath(R + '/SIM/9')})
GLib.MainLoop().run()
