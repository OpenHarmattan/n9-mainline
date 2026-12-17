#!/usr/bin/env python3
"""The host's Bluetooth adapter as a scripted peer for the N9 (Bluetooth plan, Tasks 4-5).

One subcommand per role. Each runs until Ctrl-C (obex-push: until its transfer ends) and undoes
what it changed on the host adapter.

  agent                pairing agent (NoInputNoOutput, accepts everything); the adapter is
                       discoverable and pairable while it runs
  nap                  (root) bridge n9bt0 10.77.0.1/24 served as a PAN NAP; removed on exit
  gatt                 LE advertisement "n9-peer" + one service, characteristic reads "n9-gatt-ok"
  hog                  gatt + a HID-over-GATT keyboard that types "n9" once a second while the
                       phone is subscribed to its input report
  rfcomm               RFCOMM listener on channel 22 that echoes lines back
  obex-agent           Agent1 on the session obexd: accepts pushes into build/hw/bt-obex-in/
                       (if the desktop already has an agent: watches, accept the push there)
  obex-push ADDR FILE  Object Push FILE to ADDR; exit 0 when the transfer is complete

Needs python-dbus and python-gobject (and obexd from bluez-obex for the obex roles). Addresses
seen here belong in build/hw/ logs only, never in the repo.
"""
import argparse
import os
import signal
import socket
import subprocess
import sys

import dbus
import dbus.exceptions
import dbus.mainloop.glib
import dbus.service
from gi.repository import GLib

BLUEZ = "org.bluez"
OBEX = "org.bluez.obex"
DBUS_OM = "org.freedesktop.DBus.ObjectManager"
DBUS_PROP = "org.freedesktop.DBus.Properties"

# Fixed UUIDs (Task 5 reads the characteristic by its UUID on the phone).
GATT_SERVICE_UUID = "6e390001-6b2a-4c38-9a35-7e5b0f9c1a01"
GATT_CHAR_UUID = "6e390002-6b2a-4c38-9a35-7e5b0f9c1a01"
GATT_VALUE = b"n9-gatt-ok"
HID_SERVICE_UUID = "00001812-0000-1000-8000-00805f9b34fb"
HID_INFO_UUID = "00002a4a-0000-1000-8000-00805f9b34fb"
HID_REPORT_MAP_UUID = "00002a4b-0000-1000-8000-00805f9b34fb"
HID_CONTROL_POINT_UUID = "00002a4c-0000-1000-8000-00805f9b34fb"
HID_REPORT_UUID = "00002a4d-0000-1000-8000-00805f9b34fb"
HID_PROTOCOL_MODE_UUID = "00002a4e-0000-1000-8000-00805f9b34fb"
REPORT_REF_UUID = "00002908-0000-1000-8000-00805f9b34fb"
BATTERY_SERVICE_UUID = "0000180f-0000-1000-8000-00805f9b34fb"
BATTERY_LEVEL_UUID = "00002a19-0000-1000-8000-00805f9b34fb"
DIS_SERVICE_UUID = "0000180a-0000-1000-8000-00805f9b34fb"
PNP_ID_UUID = "00002a50-0000-1000-8000-00805f9b34fb"

RFCOMM_CHANNEL = 22
NAP_BRIDGE = "n9bt0"
NAP_ADDR = "10.77.0.1/24"
REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OBEX_IN = os.path.join(REPO, "build", "hw", "bt-obex-in")

# Boot-protocol keyboard, no report ID: 8-byte input report (modifiers, reserved, 6 keys).
KEYBOARD_REPORT_MAP = bytes([
    0x05, 0x01, 0x09, 0x06, 0xA1, 0x01,             # Generic Desktop, Keyboard, Application
    0x05, 0x07, 0x19, 0xE0, 0x29, 0xE7,             # modifiers E0..E7
    0x15, 0x00, 0x25, 0x01, 0x75, 0x01, 0x95, 0x08, 0x81, 0x02,
    0x95, 0x01, 0x75, 0x08, 0x81, 0x01,             # reserved byte
    0x95, 0x05, 0x75, 0x01, 0x05, 0x08, 0x19, 0x01, 0x29, 0x05, 0x91, 0x02,  # LEDs
    0x95, 0x01, 0x75, 0x03, 0x91, 0x01,             # LED padding
    0x95, 0x06, 0x75, 0x08, 0x15, 0x00, 0x25, 0x65,
    0x05, 0x07, 0x19, 0x00, 0x29, 0x65, 0x81, 0x00,  # 6 key codes
    0xC0,
])
KEY_N, KEY_9 = 0x11, 0x26


def say(*a):
    print("bt-peer:", *a, flush=True)


def bytes_value(b):
    return dbus.Array([dbus.Byte(x) for x in b], signature="y")


class Runner:
    """Main loop with Ctrl-C/SIGTERM handling and cleanup callbacks run in reverse order."""

    def __init__(self, session=False):
        dbus.mainloop.glib.DBusGMainLoop(set_as_default=True)
        self.bus = dbus.SessionBus() if session else dbus.SystemBus()
        self.loop = GLib.MainLoop()
        self.cleanups = []
        self.rc = 0
        try:
            from gi.repository import GLibUnix
            signal_add = GLibUnix.signal_add
        except ImportError:  # GLib < 2.80
            signal_add = GLib.unix_signal_add
        for sig in (signal.SIGINT, signal.SIGTERM):
            signal_add(GLib.PRIORITY_HIGH, sig, self.quit)

    def quit(self, rc=None):
        if rc is not None:
            self.rc = rc
        self.loop.quit()
        return GLib.SOURCE_REMOVE

    def run(self):
        try:
            self.loop.run()
        finally:
            for i, fn in enumerate(reversed(self.cleanups)):
                say(f"cleanup {i + 1}/{len(self.cleanups)}")
                try:
                    fn()
                except Exception as e:  # keep cleaning up
                    say("cleanup:", e)
        return self.rc


def adapter_path(bus, name):
    om = dbus.Interface(bus.get_object(BLUEZ, "/"), DBUS_OM)
    for path, ifaces in om.GetManagedObjects().items():
        if "org.bluez.Adapter1" in ifaces and path.endswith("/" + name):
            return path
    sys.exit(f"bt-peer: adapter {name} not found")


def set_adapter(r, path, **props):
    """Set Adapter1 properties now and restore their old values at exit."""
    p = dbus.Interface(r.bus.get_object(BLUEZ, path), DBUS_PROP)
    for k, v in props.items():
        old = p.Get("org.bluez.Adapter1", k)
        p.Set("org.bluez.Adapter1", k, v)
        r.cleanups.append(lambda k=k, old=old: p.Set("org.bluez.Adapter1", k, old, timeout=5))


# ---- agent --------------------------------------------------------------------------------

class Agent(dbus.service.Object):
    """org.bluez.Agent1 that accepts every request (the host is a test peer)."""

    @dbus.service.method("org.bluez.Agent1", in_signature="", out_signature="")
    def Release(self):
        say("agent released")

    @dbus.service.method("org.bluez.Agent1", in_signature="o", out_signature="s")
    def RequestPinCode(self, device):
        say("pin code requested, answering 0000")
        return "0000"

    @dbus.service.method("org.bluez.Agent1", in_signature="os", out_signature="")
    def DisplayPinCode(self, device, pincode):
        say("display pin", pincode)

    @dbus.service.method("org.bluez.Agent1", in_signature="o", out_signature="u")
    def RequestPasskey(self, device):
        return dbus.UInt32(0)

    @dbus.service.method("org.bluez.Agent1", in_signature="ouq", out_signature="")
    def DisplayPasskey(self, device, passkey, entered):
        say("display passkey", passkey)

    @dbus.service.method("org.bluez.Agent1", in_signature="ou", out_signature="")
    def RequestConfirmation(self, device, passkey):
        say("confirmation accepted", passkey)

    @dbus.service.method("org.bluez.Agent1", in_signature="o", out_signature="")
    def RequestAuthorization(self, device):
        say("pairing authorized")

    @dbus.service.method("org.bluez.Agent1", in_signature="os", out_signature="")
    def AuthorizeService(self, device, uuid):
        say("service authorized", uuid)

    @dbus.service.method("org.bluez.Agent1", in_signature="", out_signature="")
    def Cancel(self):
        say("agent request cancelled")


def cmd_agent(a):
    r = Runner()
    ad = adapter_path(r.bus, a.adapter)
    path = "/n9peer/agent"
    Agent(r.bus, path)
    mgr = dbus.Interface(r.bus.get_object(BLUEZ, "/org/bluez"), "org.bluez.AgentManager1")
    mgr.RegisterAgent(path, "NoInputNoOutput")
    r.cleanups.append(lambda: mgr.UnregisterAgent(path, timeout=5))
    mgr.RequestDefaultAgent(path)
    set_adapter(r, ad, Powered=dbus.Boolean(True), Pairable=dbus.Boolean(True),
                DiscoverableTimeout=dbus.UInt32(0), Discoverable=dbus.Boolean(True))
    say(f"agent ready on {a.adapter}: NoInputNoOutput, discoverable and pairable (Ctrl-C ends)")
    return r.run()


# ---- nap ----------------------------------------------------------------------------------

def ip(*args, check=True):
    return subprocess.run(["ip", *args], check=check)


def cmd_nap(a):
    if os.geteuid() != 0:
        sys.exit("bt-peer: nap needs root (bridge and NetworkServer1)")
    r = Runner()
    ad = adapter_path(r.bus, a.adapter)
    if subprocess.run(["ip", "link", "show", NAP_BRIDGE], capture_output=True).returncode == 0:
        sys.exit(f"bt-peer: {NAP_BRIDGE} already exists; remove it first")
    ip("link", "add", NAP_BRIDGE, "type", "bridge")
    r.cleanups.append(lambda: ip("link", "del", NAP_BRIDGE, check=False))
    ip("link", "set", NAP_BRIDGE, "type", "bridge", "stp_state", "0", "forward_delay", "0")
    ip("addr", "add", NAP_ADDR, "dev", NAP_BRIDGE)
    ip("link", "set", NAP_BRIDGE, "up")
    ns = dbus.Interface(r.bus.get_object(BLUEZ, ad), "org.bluez.NetworkServer1")
    ns.Register("nap", NAP_BRIDGE)
    r.cleanups.append(lambda: ns.Unregister("nap", timeout=5))
    say(f"NAP on {a.adapter}: bridge {NAP_BRIDGE} {NAP_ADDR} (phone: 10.77.0.2/24; Ctrl-C ends)")
    return r.run()


# ---- GATT application and advertisement ----------------------------------------------------

class Application(dbus.service.Object):
    def __init__(self, bus, path):
        self.path = path
        self.services = []
        super().__init__(bus, path)

    @dbus.service.method(DBUS_OM, out_signature="a{oa{sa{sv}}}")
    def GetManagedObjects(self):
        out = {}
        for s in self.services:
            out[s.path] = s.props()
            for c in s.chars:
                out[c.path] = c.props()
                for d in c.descs:
                    out[d.path] = d.props()
        return out


class Service(dbus.service.Object):
    def __init__(self, bus, app, idx, uuid):
        self.path = f"{app.path}/service{idx}"
        self.uuid = uuid
        self.chars = []
        super().__init__(bus, self.path)
        app.services.append(self)

    def props(self):
        return {"org.bluez.GattService1": {"UUID": self.uuid, "Primary": dbus.Boolean(True)}}


class Characteristic(dbus.service.Object):
    """GattCharacteristic1 with a static or callable value; notifies through PropertiesChanged."""

    def __init__(self, bus, svc, idx, uuid, flags, value=b"", on_write=None, on_notify=None):
        self.path = f"{svc.path}/char{idx}"
        self.svc, self.uuid, self.flags = svc, uuid, flags
        self.value = bytes(value)
        self.on_write, self.on_notify = on_write, on_notify
        self.notifying = False
        self.descs = []
        super().__init__(bus, self.path)
        svc.chars.append(self)

    def props(self):
        return {"org.bluez.GattCharacteristic1": {
            "Service": dbus.ObjectPath(self.svc.path), "UUID": self.uuid,
            "Flags": dbus.Array(self.flags, signature="s")}}

    @dbus.service.method("org.bluez.GattCharacteristic1", in_signature="a{sv}", out_signature="ay")
    def ReadValue(self, options):
        say("read", self.uuid)
        return bytes_value(self.value)

    @dbus.service.method("org.bluez.GattCharacteristic1", in_signature="aya{sv}")
    def WriteValue(self, value, options):
        self.value = bytes(value)
        say("write", self.uuid, self.value.hex())
        if self.on_write:
            self.on_write(self.value)

    @dbus.service.method("org.bluez.GattCharacteristic1")
    def StartNotify(self):
        say("notify on", self.uuid)
        self.notifying = True
        if self.on_notify:
            self.on_notify(True)

    @dbus.service.method("org.bluez.GattCharacteristic1")
    def StopNotify(self):
        say("notify off", self.uuid)
        self.notifying = False
        if self.on_notify:
            self.on_notify(False)

    def notify(self, value):
        self.value = bytes(value)
        if self.notifying:
            self.PropertiesChanged("org.bluez.GattCharacteristic1",
                                   {"Value": bytes_value(self.value)}, [])

    @dbus.service.signal(DBUS_PROP, signature="sa{sv}as")
    def PropertiesChanged(self, interface, changed, invalidated):
        pass


class Descriptor(dbus.service.Object):
    def __init__(self, bus, char, idx, uuid, flags, value):
        self.path = f"{char.path}/desc{idx}"
        self.char, self.uuid, self.flags, self.value = char, uuid, flags, bytes(value)
        super().__init__(bus, self.path)
        char.descs.append(self)

    def props(self):
        return {"org.bluez.GattDescriptor1": {
            "Characteristic": dbus.ObjectPath(self.char.path), "UUID": self.uuid,
            "Flags": dbus.Array(self.flags, signature="s")}}

    @dbus.service.method("org.bluez.GattDescriptor1", in_signature="a{sv}", out_signature="ay")
    def ReadValue(self, options):
        return bytes_value(self.value)


class Advertisement(dbus.service.Object):
    def __init__(self, bus, path, props):
        self.path, self._props = path, props
        super().__init__(bus, path)

    @dbus.service.method(DBUS_PROP, in_signature="s", out_signature="a{sv}")
    def GetAll(self, interface):
        return self._props

    @dbus.service.method("org.bluez.LEAdvertisement1")
    def Release(self):
        say("advertisement released")


def gatt_app(r):
    app = Application(r.bus, "/n9peer")
    svc = Service(r.bus, app, 0, GATT_SERVICE_UUID)
    Characteristic(r.bus, svc, 0, GATT_CHAR_UUID, ["read"], GATT_VALUE)
    return app


def hog_services(r, app):
    """HID service (keyboard), Battery and Device Information. Returns the input report."""
    hid = Service(r.bus, app, 1, HID_SERVICE_UUID)
    # bcdHID 1.11, country 0, flags: normally connectable
    Characteristic(r.bus, hid, 0, HID_INFO_UUID, ["encrypt-read"], [0x11, 0x01, 0x00, 0x02])
    Characteristic(r.bus, hid, 1, HID_REPORT_MAP_UUID, ["encrypt-read"], KEYBOARD_REPORT_MAP)
    Characteristic(r.bus, hid, 2, HID_CONTROL_POINT_UUID, ["write-without-response"], [0])
    Characteristic(r.bus, hid, 3, HID_PROTOCOL_MODE_UUID,
                   ["read", "write-without-response"], [0x01])  # report protocol
    report = Characteristic(r.bus, hid, 4, HID_REPORT_UUID,
                            ["encrypt-read", "notify"], bytes(8))
    Descriptor(r.bus, report, 0, REPORT_REF_UUID, ["read"], [0x00, 0x01])  # ID 0, input
    bat = Service(r.bus, app, 2, BATTERY_SERVICE_UUID)
    Characteristic(r.bus, bat, 0, BATTERY_LEVEL_UUID, ["read"], [100])
    dis = Service(r.bus, app, 3, DIS_SERVICE_UUID)
    # PnP ID: USB-IF vendor source, vendor 0x1d6b (Linux Foundation), product 0x0246, ver 1
    Characteristic(r.bus, dis, 0, PNP_ID_UUID, ["read"], [0x02, 0x6b, 0x1d, 0x46, 0x02, 0x00, 0x01])
    return report


def serve_gatt(a, hog):
    r = Runner()
    ad = adapter_path(r.bus, a.adapter)
    set_adapter(r, ad, Powered=dbus.Boolean(True))
    app = gatt_app(r)
    report = hog_services(r, app) if hog else None
    gm = dbus.Interface(r.bus.get_object(BLUEZ, ad), "org.bluez.GattManager1")
    lm = dbus.Interface(r.bus.get_object(BLUEZ, ad), "org.bluez.LEAdvertisingManager1")

    adv_props = {"Type": "peripheral", "LocalName": "n9-peer",
                 "ServiceUUIDs": dbus.Array([GATT_SERVICE_UUID], signature="s")}
    if hog:
        # The 128-bit UUID and the name fill the 31 bytes: the HID UUID goes in the scan response.
        adv_props["Appearance"] = dbus.UInt16(0x03C1)  # keyboard
        adv_props["ScanResponseServiceUUIDs"] = dbus.Array(["1812"], signature="s")
    adv = Advertisement(r.bus, "/n9peer/adv0", adv_props)

    def failed(what):
        def cb(e):
            say(f"{what} failed: {e.get_dbus_name()}: {e.get_dbus_message()}")
            r.quit(1)
        return cb

    def app_ok():
        say("GATT application registered")
        r.cleanups.append(lambda: gm.UnregisterApplication(app.path, timeout=5))

    def adv_ok():
        say("advertising as n9-peer")
        r.cleanups.append(lambda: lm.UnregisterAdvertisement(adv.path, timeout=5))

    gm.RegisterApplication(app.path, {}, reply_handler=app_ok,
                           error_handler=failed("RegisterApplication"))
    lm.RegisterAdvertisement(adv.path, {}, reply_handler=adv_ok,
                             error_handler=failed("RegisterAdvertisement"))
    say(f"service {GATT_SERVICE_UUID}")
    say(f"characteristic {GATT_CHAR_UUID} = {GATT_VALUE.decode()}")

    if hog:
        say(f"HID service {HID_SERVICE_UUID}, input report {HID_REPORT_UUID}")
        seq = [bytes([0, 0, KEY_N, 0, 0, 0, 0, 0]), bytes(8),
               bytes([0, 0, KEY_9, 0, 0, 0, 0, 0]), bytes(8)]

        def type_n9():
            if report.notifying:
                for i, rep in enumerate(seq):
                    GLib.timeout_add(i * 40, lambda rep=rep: report.notify(rep) and False)
                say("typed n9")
            return GLib.SOURCE_CONTINUE

        GLib.timeout_add_seconds(1, type_n9)
    say("Ctrl-C ends")
    return r.run()


def cmd_gatt(a):
    return serve_gatt(a, hog=False)


def cmd_hog(a):
    return serve_gatt(a, hog=True)


# ---- rfcomm -------------------------------------------------------------------------------

def cmd_rfcomm(a):
    srv = socket.socket(socket.AF_BLUETOOTH, socket.SOCK_STREAM, socket.BTPROTO_RFCOMM)
    srv.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    srv.bind((socket.BDADDR_ANY, RFCOMM_CHANNEL))
    srv.listen(1)
    say(f"RFCOMM echo on channel {RFCOMM_CHANNEL} (Ctrl-C ends)")
    try:
        while True:
            conn, peer = srv.accept()
            say("connected", peer[0])
            with conn:
                f = conn.makefile("rwb", buffering=0)
                try:
                    for line in f:
                        say("echo", line.rstrip().decode(errors="replace"))
                        f.write(line)
                except ConnectionResetError:
                    pass  # the phone hung up mid-read: an ordinary end of a session
            say("disconnected")
    except KeyboardInterrupt:
        pass
    finally:
        srv.close()
    return 0


# ---- obex ---------------------------------------------------------------------------------

class ObexAgent(dbus.service.Object):
    def __init__(self, bus, path):
        self.bus = bus
        super().__init__(bus, path)

    @dbus.service.method("org.bluez.obex.Agent1", in_signature="o", out_signature="s")
    def AuthorizePush(self, transfer):
        p = dbus.Interface(self.bus.get_object(OBEX, transfer), DBUS_PROP)
        name = os.path.basename(str(p.Get("org.bluez.obex.Transfer1", "Name"))) or "unnamed"
        size = p.Get("org.bluez.obex.Transfer1", "Size")
        dest = os.path.join(OBEX_IN, name)
        say(f"accepting push {name} ({size} bytes) -> {dest}")
        return dest

    @dbus.service.method("org.bluez.obex.Agent1")
    def Release(self):
        say("obex agent released")

    @dbus.service.method("org.bluez.obex.Agent1")
    def Cancel(self):
        say("push cancelled")


def obex_manager(r):
    try:
        return r.bus.get_object(OBEX, "/org/bluez/obex")
    except dbus.exceptions.DBusException as e:
        sys.exit(f"bt-peer: no obexd on the session bus ({e.get_dbus_name()}); "
                 "install bluez-obex")


def cmd_obex_agent(a):
    os.makedirs(OBEX_IN, exist_ok=True)
    r = Runner(session=True)
    path = "/n9peer/obexagent"
    ObexAgent(r.bus, path)
    mgr = dbus.Interface(obex_manager(r), "org.bluez.obex.AgentManager1")
    try:
        mgr.RegisterAgent(path)
        r.cleanups.append(lambda: mgr.UnregisterAgent(path))
        where = f"pushes go to {OBEX_IN}"
    except dbus.exceptions.DBusException as e:
        if e.get_dbus_name() != "org.bluez.obex.Error.AlreadyExists":
            raise
        # obexd takes one agent; a desktop (KDE's bluedevil, GNOME) registers its own on start.
        where = ("another agent (the desktop's) is registered: accept the push there; "
                 "the saved file's path is logged when it completes")

    def changed(iface, props, inval, path=None):
        if "Status" in props:
            st = props["Status"]
            say("transfer", path, st)
            if st == "complete":
                try:
                    tp = dbus.Interface(r.bus.get_object(OBEX, path), DBUS_PROP)
                    say("saved", tp.Get("org.bluez.obex.Transfer1", "Filename"))
                except dbus.exceptions.DBusException:
                    pass  # the transfer object may already be gone
    r.bus.add_signal_receiver(changed, "PropertiesChanged",
                              dbus_interface=DBUS_PROP, arg0="org.bluez.obex.Transfer1",
                              path_keyword="path")
    say(f"OBEX agent: {where} (Ctrl-C ends)")
    return r.run()


def cmd_obex_push(a):
    src = os.path.abspath(a.file)
    if not os.path.isfile(src):
        sys.exit(f"bt-peer: {src}: no such file")
    r = Runner(session=True)
    client = dbus.Interface(obex_manager(r), "org.bluez.obex.Client1")
    session = client.CreateSession(a.addr, {"Target": "opp"}, timeout=60)
    r.cleanups.append(lambda: client.RemoveSession(session))
    op = dbus.Interface(r.bus.get_object(OBEX, session), "org.bluez.obex.ObjectPush1")
    transfer, _ = op.SendFile(src)
    r.rc = 1

    def changed(iface, props, inval):
        st = props.get("Status")
        if st:
            say("status", st)
        if st == "complete":
            r.quit(0)
        elif st == "error":
            r.quit(1)
    r.bus.add_signal_receiver(changed, "PropertiesChanged",
                              dbus_interface=DBUS_PROP, path=transfer,
                              arg0="org.bluez.obex.Transfer1")
    say(f"pushing {src} ({os.path.getsize(src)} bytes)")
    return r.run()


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("--adapter", default="hci0")
    sub = ap.add_subparsers(dest="cmd", required=True)
    for name, fn in [("agent", cmd_agent), ("nap", cmd_nap), ("gatt", cmd_gatt),
                     ("hog", cmd_hog), ("rfcomm", cmd_rfcomm), ("obex-agent", cmd_obex_agent)]:
        sub.add_parser(name).set_defaults(fn=fn)
    p = sub.add_parser("obex-push")
    p.add_argument("addr")
    p.add_argument("file")
    p.set_defaults(fn=cmd_obex_push)
    a = ap.parse_args()
    return a.fn(a)


if __name__ == "__main__":
    sys.exit(main())
