#!/usr/bin/env python3
"""Modem test through oFono, runs on the phone. Started by scripts/modem-test.sh, modes there.

Private data (PIN, IMEI, SIM and phone numbers, message text) is shown on the owner's screen
at most, never written to the log. The modem ends up off unless --keep is given.
"""
import argparse
import getpass
import importlib.machinery
import importlib.util
import json
import pathlib
import re
import secrets
import socket
import subprocess
import sys
import time

MODEM = "org.ofono.Modem"
SIM = "org.ofono.SimManager"
RADIO = "org.ofono.RadioSettings"
NET = "org.ofono.NetworkRegistration"
CONN = "org.ofono.ConnectionManager"
CTX = "org.ofono.ConnectionContext"
MSGS = "org.ofono.MessageManager"
MSG = "org.ofono.Message"
CALLS = "org.ofono.VoiceCallManager"
CALL = "org.ofono.VoiceCall"

MODES = ("probe", "cycle", "idle", "idle-net", "sim", "network", "sms", "sms-late", "data", "call",
         "link", "call-sound", "off")
MIN_BATTERY = 50
LATE = 240          # seconds of quiet before the owner sends the late SMS
PHASE = (10, 20)    # idle: seconds to settle, seconds to measure
RAMP = 100          # link: test frames
TALK = 60           # call-sound: seconds, or until the other side hangs up
TALK_MIN = 15
FRAMES = (45, 55)   # call-sound: speech frames a second, each way. 50 is right
LOST = 10           # call-sound: percent of the sound that may be dropped or replaced by silence, each way
FILL_MS = 100       # call-sound: sound waiting for the earpiece, at most


class BusError(Exception):
    """A D-Bus call failed; the text is the error's name."""


class Fail(Exception):
    """The test cannot go on."""


class Log:
    def __init__(self, out, screen, stamp=lambda: ""):
        self.out, self.screen, self.stamp, self.patterns = out, screen, stamp, []

    def secret(self, value):
        value = str(value)
        digits = re.sub(r"\D", "", value)
        if digits and not re.search(r"[^\d\s()+-]", value):
            for d in {digits, digits[-9:]}:
                self.patterns.append(r"\+?" + r"[\s-]*".join(d))
        elif value.strip():
            self.patterns.append(re.escape(value))

    def mask(self, text):
        for p in sorted(self.patterns, key=len, reverse=True):
            text = re.sub(p, "<private>", text)
        return re.sub(r"\+?\d{9,}[0-9A-Fa-f]*", "<number>", text)

    def __call__(self, text):
        text = self.stamp() + self.mask(text)
        for f in (self.out, self.screen):
            f.write(text + "\n")
            f.flush()

    def private(self, text):
        """For the owner's eyes only."""
        self.screen.write(text + "\n")
        self.screen.flush()


def phone_number(text):
    """A normal phone number, or None. Everything short, thus every emergency number, is refused."""
    n = re.sub(r"[\s()-]", "", text)
    if not re.fullmatch(r"\+?[0-9]{7,15}", n):
        return None
    return n


class Tool:
    def __init__(self, bus, phone, log):
        self.bus, self.phone, self.log = bus, phone, log
        self.m = None
        self.outgoing = False   # sending and calling cost money: only when asked for

    # --- helpers ---
    def wait(self, what, seconds, check):
        """Poll check() until it returns something true. Missing interfaces count as not yet."""
        start = self.phone.clock()
        while True:
            try:
                got = check()
            except BusError:
                got = None
            took = self.phone.clock() - start
            if got:
                self.log(f"{what}: after {took:.1f} s")
                return got
            if took >= seconds:
                raise Fail(f"{what}: not within {seconds} s")
            self.phone.sleep(0.5)

    def prop(self, iface, name, path=None):
        return self.bus.props(path or self.m, iface).get(name)

    # --- steps, each brings up what it needs ---
    def power(self):
        self.phone.start()
        self.m = self.wait("oFono found the modem", 20, self.bus.modem)
        if not self.prop(MODEM, "Powered"):
            self.bus.set(self.m, MODEM, "Powered", True)
        self.wait("modem on", 60, lambda: self.prop(MODEM, "Powered"))

    def unlock(self):
        self.power()
        self.wait("SIM found", 20, lambda: self.prop(SIM, "Present"))
        p = self.bus.props(self.m, SIM)
        need = p.get("PinRequired")
        if need == "none":
            self.log("SIM needs no PIN")
        elif need != "pin":
            raise Fail(f"the SIM asks for '{need}'. Not handled here: unlock it in another phone")
        else:
            self.enter_pin(p.get("Retries") or {})
        # The IMSI can take a moment to read. Known values are masked wherever they turn up.
        self.wait("SIM ready", 60, lambda: self.prop(SIM, "SubscriberIdentity"))
        p = self.bus.props(self.m, SIM)
        for name in ("SubscriberIdentity", "CardIdentifier"):
            self.log.secret(p.get(name) or "")
        for n in p.get("SubscriberNumbers") or []:
            self.log.secret(n)

    def enter_pin(self, retries):
        marker = self.phone.marker
        if marker.exists():
            raise Fail("the last PIN attempt failed or was cut off. Unlock the SIM in another phone, "
                       f"which gives back all 3 attempts, then remove {marker} on the N9")
        left = retries.get("pin")
        if left is not None and left < 3:
            raise Fail(f"only {left} PIN attempts left, 3 needed")
        # oFono cannot ask a Nokia modem how many attempts are left, so the owner has to know.
        if left is None and self.phone.ask("Was the last PIN entered for this SIM, in any phone, "
                                           "correct? One attempt will be used. [y/N] ") != "y":
            raise Fail("unlock the SIM in another phone first")
        pin = self.phone.ask_secret("SIM PIN (not shown): ")
        if not re.fullmatch(r"[0-9]{4,8}", pin):
            raise Fail("a PIN has 4 to 8 digits; nothing was sent to the SIM")
        self.log.secret(pin)
        marker.parent.mkdir(parents=True, exist_ok=True)
        marker.touch()
        try:
            self.bus.call(self.m, SIM, "EnterPin", "pin", pin)
        except BusError as e:
            raise Fail(f"the SIM did not accept the PIN ({e}). Not trying again") from None
        self.wait("PIN accepted", 20, lambda: self.prop(SIM, "PinRequired") == "none")
        marker.unlink()

    def online(self):
        level = self.phone.battery()
        if level is None or level < MIN_BATTERY:
            raise Fail(f"battery at {level} %, the radio tests need {MIN_BATTERY} %")
        self.unlock()
        if not self.prop(MODEM, "Online"):
            self.bus.set(self.m, MODEM, "Online", True)
        # oFono attaches to packet data by default. No connection is open, but turn it off anyway.
        self.wait("data settings", 30, lambda: self.bus.props(self.m, CONN))
        self.data_off()

        def registered():
            status = self.prop(NET, "Status")
            if status in ("roaming", "denied"):
                raise Fail(f"network: {status}")
            return status == "registered"
        self.wait("registered", 120, registered)
        # The N9's modem refuses this setting while the radio is off, and until it has been set
        # once it reports a mode that oFono does not know, which makes reading it fail.
        if not self.only_2g():
            self.bus.set(self.m, RADIO, "TechnologyPreference", "gsm")
            self.wait("2G only", 20, self.only_2g)
            self.phone.sleep(3)     # it drops the network and searches again
            self.wait("registered on 2G", 120, registered)

    def only_2g(self):
        try:
            return self.prop(RADIO, "TechnologyPreference") == "gsm"
        except BusError:
            return False

    def data_off(self):
        if self.prop(CONN, "Powered"):
            self.bus.set(self.m, CONN, "Powered", False)
        self.wait("mobile data off", 30, lambda: not self.prop(CONN, "Attached")
                  and not self.prop(CONN, "Powered") or None)

    def ask_number(self):
        n = phone_number(self.phone.ask("Number of your other phone: "))
        if not n:
            raise Fail("not a normal phone number; short and emergency numbers are refused")
        self.log.secret(n)
        return n

    # --- modes ---
    def do_probe(self, _):
        self.power()
        p = self.wait("identification", 30, lambda: (
            lambda q: q if q.get("Revision") and q.get("Serial") else None)(
                self.bus.props(self.m, MODEM)))
        self.log.secret(p["Serial"])
        self.log(f"maker {p.get('Manufacturer')}, model {p.get('Model')}, "
                 f"revision {str(p['Revision']).splitlines()[0]}, IMEI {len(p['Serial'])} digits")
        self.log(f"phonet0 {self.phone.link()}")
        try:
            self.log(f"SIM present: {bool(self.prop(SIM, 'Present'))}")
        except BusError:
            self.log("SIM present: unknown")

    def do_cycle(self, count):
        for i in range(1, count + 1):
            self.log(f"cycle {i} of {count}")
            self.power()
            self.off()

    def do_idle(self, _, prepare=None):
        if self.phone.ask("Stop charging for about 3 minutes and blank the screen, so that the gauge shows what the phone "
                          "draws? [y/N] ") != "y":
            raise Fail("not measured")
        self.off()
        self.phone.charging(False)
        try:
            self.phone.dark()
            self.measure("modem off")
            for _ in range(2):      # twice, so that drift does not look like the modem
                (prepare or self.power)()
                self.measure("modem on" if prepare is None else "registered")
                self.off()
                self.measure("modem off again")
        finally:
            self.phone.charging(True)

    def do_idle_net(self, _):
        self.do_idle(_, self.online)

    def measure(self, what):
        self.phone.sleep(PHASE[0])
        ret, values = self.phone.core_retentions(), []
        end = self.phone.clock() + PHASE[1]
        while self.phone.clock() < end:
            values.append(self.phone.current_ma())
            self.phone.sleep(2)
        self.log(f"{what}: {sum(values) / len(values):.1f} mA (from {min(values):.0f} to "
                 f"{max(values):.0f}), core retentions {self.phone.core_retentions() - ret}")

    def do_sim(self, _):
        self.unlock()

    def do_network(self, _):
        self.online()
        p = self.bus.props(self.m, NET)
        self.log.private(f"operator: {p.get('Name')}")
        self.log(f"technology {p.get('Technology')}, strength {int(p.get('Strength') or 0)} %")

    def do_sms(self, _):
        self.online()
        number = self.ask_number() if self.outgoing else None
        # Incoming first: it is free, and a failure there must not cost another message.
        self.receive("Now send any SMS to the N9.")
        if not number:
            self.log("nothing sent (--outgoing sends one message)")
            return
        text = f"N9 test {secrets.token_hex(3)}"
        path = self.bus.call(self.m, MSGS, "SendMessage", number, text)

        def sent():
            state = self.bus.message_state(path)
            if state == "failed":
                raise Fail("the network did not take the message")
            return state == "sent"
        self.wait("message sent", 60, sent)
        if self.phone.ask(f"Did '{text}' arrive on the other phone? [y/N] ") != "y":
            raise Fail("sent, but it did not arrive")

    def do_sms_late(self, _):
        self.online()
        self.log(f"idle for {LATE} s")
        self.phone.sleep(LATE)
        self.receive("Now send any SMS to the N9.")

    def receive(self, prompt):
        self.log(prompt)
        got = self.bus.next_message(180)
        if not got:
            raise Fail("no message within 180 s")
        text, info = got
        self.log.secret(info.get("Sender") or "")
        self.log.private(f"received: {text}")
        self.log(f"message received, {len(text)} characters")

    def do_data(self, _):
        self.online()
        route = self.phone.route()
        old = self.bus.call(self.m, CONN, "GetContexts")
        if any(p.get("Active") for _p, p in old) or self.phone.gprs_interfaces():
            raise Fail("a data connection was already open")
        self.log("no data connection before the test")
        apn = self.phone.ask("APN of your operator: ").strip()
        user = self.phone.ask("APN user name (Enter for none): ")
        password = self.phone.ask_secret("APN password (Enter for none): ")
        if not apn:
            raise Fail("no APN")
        for s in (user, password):
            self.log.secret(s)
        ctx = self.bus.call(self.m, CONN, "AddContext", "internet")
        try:
            for name, value in (("AccessPointName", apn), ("Username", user), ("Password", password)):
                if value or name == "AccessPointName":
                    self.bus.set(ctx, CTX, name, value)
            self.bus.set(self.m, CONN, "Powered", True)
            self.wait("attached", 60, lambda: self.prop(CONN, "Attached"))
            self.bus.set(ctx, CTX, "Active", True)
            settings = self.wait("connected", 90, lambda: (
                lambda s: s if s.get("Interface") and s.get("Address") else None)(
                    self.prop(CTX, "Settings", ctx) or {}))
            ifname = settings["Interface"]
            self.log.secret(settings["Address"])
            # oFono only reports the address, giving it to the interface is the client's job.
            self.phone.set_address(ifname, settings["Address"])
            start = self.phone.clock()
            size = self.phone.fetch(ifname)
            took = max(self.phone.clock() - start, 0.1)
            self.log(f"{size} bytes over {ifname} in {took:.1f} s, {size * 8 / took / 1000:.0f} kbit/s")
            if self.phone.route() != route:
                raise Fail("the default route changed")
        finally:
            for step in (lambda: self.bus.set(ctx, CTX, "Active", False),
                         lambda: self.bus.call(self.m, CONN, "RemoveContext", ctx), self.data_off):
                try:
                    step()
                except (BusError, Fail) as e:
                    self.log(f"clean-up: {e}")
        if self.phone.gprs_interfaces():
            raise Fail("the data interface is still there")

    def do_call(self, _):
        self.online()
        number = self.ask_number() if self.outgoing else None
        try:
            # Incoming first: it is free, and it shows that a call holds.
            self.log("call the N9 from the other phone")
            path = self.wait("incoming call", 90, self.incoming)
            self.log.private("answering in 3 s")
            self.phone.sleep(3)
            self.bus.call(path, CALL, "Answer")
            self.wait("connected", 15, lambda: self.prop(CALL, "State", path) == "active")
            self.hold(path)
            self.hang_up()
            if not number:
                self.log("nobody called (--outgoing rings the other phone)")
                return
            # Outgoing: ring only, so that it is normally not charged.
            self.log("calling the other phone: do NOT answer or reject, it stops after a few seconds")
            path = self.bus.call(self.m, CALLS, "Dial", number, "default")
            state = self.wait("ringing", 60, lambda: (
                lambda s: s if s in ("alerting", "active") else None)(self.prop(CALL, "State", path)))
            if state == "active":
                raise Fail("something answered at once, perhaps voicemail; hanging up")
            for _ in range(3):
                self.phone.sleep(1)
                if self.prop(CALL, "State", path) != "alerting":
                    raise Fail("the call was answered or ended while ringing")
        finally:
            self.hang_up()

    def do_link(self, _):
        """The modem's own test of the speech link: no SIM, no radio."""
        self.power()
        code, text = self.phone.ramp(RAMP)
        self.log(text)
        if code or f"ramp: {RAMP}/{RAMP}" not in text:
            raise Fail("not all test frames came back intact")

    def do_call_sound(self, _):
        """One incoming call with sound. Never dials."""
        if self.outgoing:
            raise Fail("call-sound takes incoming calls only")
        self.online()
        start = self.phone.stamp()
        try:
            self.log("call the N9 from the other phone")
            path = self.wait("incoming call", 90, self.incoming)
            self.log("answering in 3 s: hold the N9 like a phone, count aloud on both sides")
            self.phone.sleep(3)
            self.bus.call(path, CALL, "Answer")
            self.wait("connected", 15, lambda: self.prop(CALL, "State", path) == "active")
            busy, total = self.phone.cpu_busy()
            self.talk(path)
            now_busy, now_total = self.phone.cpu_busy()
            self.log(f"CPU {100 * (now_busy - busy) / max(now_total - total, 0.01):.0f} % busy during the call")
        finally:
            self.hang_up()
        ended = self.wait("sound stopped", 10, lambda: next(
            (text for _t, text in self.phone.sound_log(start) if "exit code" in text), None))
        self.judge(self.phone.sound_log(start), ended)
        if self.phone.link_users():
            raise Fail("the speech link is still open")
        self.wait("speaker selected again", 10, lambda: self.phone.output() == "Speaker")

    def talk(self, path):
        for second in range(TALK):
            self.phone.sleep(1)
            try:
                state = self.prop(CALL, "State", path)
            except BusError:
                state = None
            if state not in ("active", "held"):
                if second < TALK_MIN:
                    raise Fail(f"the call ended after {second} s")
                self.log(f"the other side hung up after {second} s")
                return
        self.log(f"the call held for {TALK} s")

    def judge(self, journal, ended):
        sound = []
        for stamp, text in journal:
            self.log(f"  {text}")
            if text.startswith("{"):
                row = json.loads(text)
                if row["state"] == "sound":
                    sound.append((stamp, row))
        if len(sound) < 2:
            raise Fail("no sound went over the link")
        (first, a), (last, b) = sound[0], sound[-1]
        wrong = []
        for way in ("dl", "ul"):
            rate = (b[way] - a[way]) / (last - first)
            self.log(f"{way}: {rate:.1f} frames a second")
            if not FRAMES[0] <= rate <= FRAMES[1]:
                wrong.append(f"{way} rate")
            lost = sum(b[f"{way}_{kind}"] - a[f"{way}_{kind}"] for kind in ("dropped", "silent"))
            lost = 100 * lost / max(b[way] - a[way], 1)
            self.log(f"{way}: {lost:.0f} % lost")
            if lost > LOST:
                wrong.append(f"{way} sound lost")
        fill = max(row["fill_ms"] for _t, row in sound)
        self.log(f"waiting sound: at most {fill} ms")
        if fill > FILL_MS:
            wrong.append("delay")
        if not ended.endswith("exit code 0"):
            wrong.append(ended)
        if wrong:
            raise Fail("wrong: " + ", ".join(wrong))

    def hang_up(self):
        try:
            self.bus.call(self.m, CALLS, "HangupAll")
        except BusError as e:
            self.log(f"hanging up: {e}")
        self.wait("ended", 15, lambda: not self.bus.call(self.m, CALLS, "GetCalls") or None)

    def incoming(self):
        for path, p in self.bus.call(self.m, CALLS, "GetCalls"):
            if p.get("State") == "incoming":
                self.log.secret(p.get("LineIdentification") or "")
                return path
        return None

    def hold(self, path):
        for _ in range(10):
            self.phone.sleep(1)
            if self.prop(CALL, "State", path) != "active":
                raise Fail("the call dropped within 10 s")
        self.log("the call held for 10 s")

    def do_off(self, _):
        pass

    # --- running a mode ---
    def off(self):
        try:
            if self.m:
                self.log("switching off")
                self.bus.set(self.m, MODEM, "Powered", False)
        except (BusError, KeyboardInterrupt) as e:
            self.log(f"switching off: {e!r}")
        self.m = None
        self.phone.stop()
        if self.phone.cmt_en() != 0:
            raise Fail("the modem's power line is still high")
        self.log("modem off")

    def run(self, mode, keep=False, count=10):
        ok = False
        try:
            getattr(self, "do_" + mode.replace("-", "_"))(count)
            ok = True
        except (Fail, BusError, OSError) as e:
            self.log(f"{mode}: {e or type(e).__name__}")
        except KeyboardInterrupt:
            self.log(f"{mode}: interrupted")
        if not keep or not ok and mode not in ("sms", "sms-late", "data", "call", "call-sound"):
            try:
                self.off()
            except (Fail, OSError) as e:
                self.log(f"FAILED to switch off: {e}")
                ok = False
        self.log(f"{mode}: {'passed' if ok else 'FAILED'}")
        return ok


class Bus:
    """The real oFono."""

    def __init__(self):
        import dbus
        import dbus.mainloop.glib
        from gi.repository import GLib
        dbus.mainloop.glib.DBusGMainLoop(set_as_default=True)
        self.dbus, self.context = dbus, GLib.MainContext.default()
        self.bus, self.inbox = dbus.SystemBus(), []
        self.bus.add_signal_receiver(lambda text, info: self.inbox.append((str(text), dict(info))),
                                     "IncomingMessage", MSGS)
        # oFono removes a message as soon as it is sent or failed, so its last state only comes
        # as a signal.
        self.states = {}
        self.bus.add_signal_receiver(self._message_changed, "PropertyChanged", MSG,
                                     path_keyword="path")

    def _message_changed(self, name, value, path):
        if name == "State":
            self.states[str(path)] = str(value)

    def message_state(self, path):
        while self.context.iteration(False):
            pass
        return self.states.get(str(path))

    def _do(self, path, iface, method, *args):
        try:
            obj = self.bus.get_object("org.ofono", path, introspect=False)
            sig = {"SetProperty": "sv", "EnterPin": "ss", "AddContext": "s", "RemoveContext": "o",
                   "SendMessage": "ss", "Dial": "ss"}.get(method, "")
            return obj.get_dbus_method(method, iface)(*args, signature=sig, timeout=120)
        except self.dbus.DBusException as e:
            raise BusError(e.get_dbus_name()) from None

    def modem(self):
        modems = self._do("/", "org.ofono.Manager", "GetModems")
        # Bluetooth phones show up here too ("/hfp/..."), so never take just any modem.
        return next((str(p) for p, _ in modems if str(p).startswith("/n900_")), None)

    def props(self, path, iface):
        return self._do(path, iface, "GetProperties")

    def set(self, path, iface, name, value):
        if isinstance(value, bool):
            value = self.dbus.Boolean(value)
        self._do(path, iface, "SetProperty", name, value)

    def call(self, path, iface, method, *args):
        return self._do(path, iface, method, *args)

    def next_message(self, timeout):
        end = time.monotonic() + timeout
        while not self.inbox and time.monotonic() < end:
            while self.context.iteration(False):
                pass
            time.sleep(0.2)
        return self.inbox.pop(0) if self.inbox else None


class Phone:
    marker = pathlib.Path("/var/lib/n9-modem/pin-tried")
    supplies = pathlib.Path("/sys/class/power_supply")
    lines = pathlib.Path("/dev/cmt")

    def gauge(self, name):
        return int(next(self.supplies.glob("bq27*")).joinpath(name).read_text())

    def battery(self):
        try:
            return self.gauge("capacity")
        except (OSError, StopIteration, ValueError):
            return None

    def current_ma(self):
        return abs(self.gauge("current_now")) / 1000

    def dark(self):
        pathlib.Path("/sys/class/graphics/fb0/blank").write_text("4")

    def charging(self, on):
        next(self.supplies.glob("bq2415*")).joinpath("high_impedance_enable").write_text(
            "0" if on else "1")

    def core_retentions(self):
        text = pathlib.Path("/sys/kernel/debug/pm_debug/count").read_text()
        return int(re.search(r"^core_pwrdm .*?,RET:(\d+)", text, re.M)[1])

    def start(self):
        subprocess.run(["systemctl", "start", "ofono"], check=True, timeout=60)

    def stop(self):
        # oFono shuts the modem down properly when it is stopped, which can take several seconds.
        subprocess.run(["systemctl", "stop", "ofono"], check=False, timeout=60)
        if self.cmt_en() != 0:
            for line in ("cmt_rst_rq", "cmt_en"):
                (self.lines / line / "value").write_text("0")

    def cmt_en(self):
        return int((self.lines / "cmt_en" / "value").read_text())

    def link(self):
        return pathlib.Path("/sys/class/net/phonet0/operstate").read_text().strip()

    def ask(self, text):
        return input(text)

    def ask_secret(self, text):
        return getpass.getpass(text)

    sleep = staticmethod(time.sleep)
    clock = staticmethod(time.monotonic)

    def route(self):
        return subprocess.run(["ip", "route", "show", "default"], check=True, capture_output=True,
                              text=True).stdout

    def gprs_interfaces(self):
        return [p.name for p in pathlib.Path("/sys/class/net").glob("gprs*")]

    def ramp(self, frames):
        done = subprocess.run(["runuser", "-u", "n9", "--", "/usr/local/libexec/n9-callpipe", "--ramp", str(frames)],
                              check=False, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, timeout=60)
        return done.returncode, done.stdout.strip()

    stamp = staticmethod(time.time)

    def cpu_busy(self):
        """Seconds since boot, busy and total."""
        ticks = [int(n) / 100 for n in pathlib.Path("/proc/stat").read_text().split("\n", 1)[0].split()[1:9]]
        return sum(ticks) - ticks[3] - ticks[4], sum(ticks)

    def sound_log(self, since):
        text = subprocess.run(["journalctl", "-u", "n9-callaudio", "-o", "short-unix", "--no-hostname",
                               f"--since=@{int(since)}"], check=False, capture_output=True, text=True).stdout
        found = re.findall(r"^(\d+\.\d+) [^:]*?\[\d+\]: (.*)$", text, re.M)
        return [(float(t), line) for t, line in found if float(t) >= since]

    def link_users(self):
        return subprocess.run(["fuser", "/dev/cmt_speech"], check=False, capture_output=True, text=True).stdout.split()

    def output(self):
        """The built-in card's output, as the call service sees it."""
        loader = importlib.machinery.SourceFileLoader("callaudio", "/usr/local/sbin/n9-callaudio")
        spec = importlib.util.spec_from_loader("callaudio", loader)
        module = importlib.util.module_from_spec(spec)
        loader.exec_module(module)
        return module.Audio(print).route()

    def set_address(self, ifname, address):
        subprocess.run(["ip", "addr", "add", f"{address}/32", "dev", ifname], check=True)

    def fetch(self, ifname, host="deb.debian.org", want=50000):
        """The start of a public file, bound to the mobile interface with a route of its own."""
        addr = socket.getaddrinfo(host, 80, socket.AF_INET, socket.SOCK_STREAM)[0][4][0]
        route = [f"{addr}/32", "dev", ifname]
        subprocess.run(["ip", "route", "add", *route], check=True)
        try:
            with socket.socket() as s:
                s.setsockopt(socket.SOL_SOCKET, socket.SO_BINDTODEVICE, ifname.encode())
                s.settimeout(30)
                s.connect((addr, 80))
                s.sendall(f"GET /debian/dists/trixie/Release HTTP/1.0\r\nHost: {host}\r\n\r\n"
                          .encode())
                data = b""
                while len(data) < want and (part := s.recv(4096)):
                    data += part
        finally:
            subprocess.run(["ip", "route", "del", *route], check=False)
        if b" 200 " not in data[:20] or b"Origin: Debian" not in data or len(data) < want:
            raise OSError(f"unexpected answer, {len(data)} bytes")
        return len(data)


def main():
    p = argparse.ArgumentParser()
    p.add_argument("mode", choices=MODES)
    p.add_argument("--keep", action="store_true")
    p.add_argument("--outgoing", action="store_true")
    p.add_argument("--count", type=int, default=10)
    p.add_argument("--log", required=True)
    a = p.parse_args()
    with open(a.log, "w", encoding="utf-8") as out:
        # The kernel log's clock, to match the two.
        log = Log(out, sys.stdout, lambda: f"[{time.clock_gettime(time.CLOCK_MONOTONIC):12.6f}] ")
        tool = Tool(Bus(), Phone(), log)
        tool.outgoing = a.outgoing
        ok = tool.run(a.mode, a.keep, a.count)
        journal = subprocess.run(["journalctl", "-b", "-u", "ofono", "-u", "n9-callaudio", "-o", "short-monotonic"],
                                 check=False, capture_output=True, text=True).stdout
        out.write("--- journal of oFono and n9-callaudio\n" + log.mask(journal))
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
