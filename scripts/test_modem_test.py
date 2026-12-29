#!/usr/bin/env python3
"""Host tests for scripts/modem_test.py: python3 -I scripts/test_modem_test.py"""
import importlib.util
import io
import json
import pathlib
import tempfile
import unittest

spec = importlib.util.spec_from_file_location(
    "modem_test", pathlib.Path(__file__).with_name("modem_test.py"))
mt = importlib.util.module_from_spec(spec)
spec.loader.exec_module(mt)

IMEI, IMSI, ICCID = "356938035643809", "260011234567890", "89480012345678901234"
NUMBER = "+48600100200"
M = "/n900_0"


class FakeBus:
    """oFono as the tool sees it. Everything the tool does lands in self.log."""

    def __init__(self, pin="1234", sim=True, required="pin", attached_by_default=True):
        self.pin, self.log, self.inbox, self.calls = pin, [], [], {}
        self.dialled = "alerting"
        self.sent_state = "sent"
        self.p = {
            (M, mt.MODEM): {"Powered": False, "Online": False, "Manufacturer": "Nokia",
                            "Model": "RM-696", "Revision": "V 1", "Serial": IMEI},
            (M, mt.SIM): {"Present": sim, "PinRequired": required, "Retries": {}},
            (M, mt.RADIO): {"TechnologyPreference": None},
            (M, mt.NET): {"Status": "registered", "Technology": "gsm", "Strength": 60,
                          "Name": "Operator"},
            (M, mt.CONN): {"Powered": attached_by_default, "Attached": attached_by_default,
                           "RoamingAllowed": False},
        }
        if sim and required == "none":
            self.unlock()

    def unlock(self):
        self.p[M, mt.SIM].update(PinRequired="none", SubscriberIdentity=IMSI, CardIdentifier=ICCID,
                                 SubscriberNumbers=[NUMBER])

    def modem(self):
        return M

    def props(self, path, iface):
        if iface == mt.CONN and not self.p[M, mt.MODEM]["Online"]:
            raise mt.BusError("org.freedesktop.DBus.Error.UnknownMethod")
        if iface == mt.RADIO and self.p[path, iface]["TechnologyPreference"] is None:
            raise mt.BusError("org.ofono.Error.Failed")
        if (path, iface) not in self.p:
            raise mt.BusError("org.freedesktop.DBus.Error.UnknownMethod")
        return dict(self.p[path, iface])

    def set(self, path, iface, name, value):
        self.log.append(("set", iface, name, value))
        if iface == mt.RADIO and not self.p[M, mt.MODEM]["Online"]:
            raise mt.BusError("org.ofono.Error.Failed")
        self.p[path, iface][name] = value
        if (iface, name) == (mt.CONN, "Powered"):
            self.p[path, iface]["Attached"] = value

    def call(self, path, iface, method, *args):
        self.log.append(("call", iface, method) + args)
        if method == "EnterPin":
            if args[1] != self.pin:
                raise mt.BusError("org.ofono.Error.Failed")
            self.unlock()
        elif method == "GetContexts":
            return [(k[0], v) for k, v in self.p.items() if k[1] == mt.CTX]
        elif method == "AddContext":
            self.p["/ctx", mt.CTX] = {"Active": False, "Settings": {
                "Interface": "gprs0", "Address": "10.1.2.3"}}
            return "/ctx"
        elif method == "RemoveContext":
            del self.p[args[0], mt.CTX]
        elif method == "SendMessage":
            return "/msg"       # gone by the time the tool looks, as with the real oFono
        elif method == "Dial":
            self.p["/call", mt.CALL] = {"State": self.dialled, "LineIdentification": args[0]}
            return "/call"
        elif method == "GetCalls":
            self.after = getattr(self, "after", 0) - 1
            if self.after == 0:
                self.p["/in", mt.CALL] = {"State": "incoming", "LineIdentification": "+48700200300"}
            return [(k[0], v) for k, v in self.p.items() if k[1] == mt.CALL]
        elif method in ("Hangup", "HangupAll"):
            self.p = {k: v for k, v in self.p.items() if k[1] != mt.CALL}
        elif method == "Answer":
            self.p[path, mt.CALL]["State"] = "active"
        return None

    def message_state(self, path):
        return self.sent_state

    def next_message(self, timeout):
        return self.inbox.pop(0) if self.inbox else None


class FakePhone:
    """Files, services and the owner's answers."""

    def __init__(self, tmp, bus, answers=(), secrets=(), battery=80):
        self.bus, self.answers, self.secrets_in = bus, list(answers), list(secrets)
        self.marker = pathlib.Path(tmp) / "pin-tried"
        self.percent, self.running, self.line = battery, False, 0
        self.fetched, self.routes = [], []
        self.default_route = "default via 192.168.2.14 dev usb0"
        self.stopped = 0
        self.now = 0.0
        self.ramp_result = (0, "ramp: 100/100")
        self.journal, self.users, self.speaker = [], [], "Speaker"

    def battery(self): return self.percent
    def start(self): self.running, self.line = True, 1
    def stop(self): self.running, self.line, self.stopped = False, 0, self.stopped + 1
    def cmt_en(self): return self.line
    def ask(self, text): return self.answers.pop(0)
    def ask_secret(self, text): return self.secrets_in.pop(0)
    def sleep(self, s): self.now += s
    def clock(self): return self.now
    def route(self): return self.default_route
    def gprs_interfaces(self): return []
    def link(self): return "up"
    def charging(self, on): self.charge = on
    def dark(self): self.screen_off = True
    def core_retentions(self): return int(self.now)
    def current_ma(self): return 50.0 if self.line else 35.0
    def set_address(self, ifname, address): self.address = (ifname, address)
    def ramp(self, frames): return self.ramp_result
    def stamp(self): return 1000.0 + self.now
    def cpu_busy(self): return self.now * 0.3, self.now
    def sound_log(self, since): return [(t, text) for t, text in self.journal if t >= since]
    def link_users(self): return self.users
    def output(self): return self.speaker
    def fetch(self, ifname): self.fetched.append(ifname); return 20000


class Base(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)

    def make(self, bus=None, **kw):
        self.bus = bus or FakeBus()
        self.phone = FakePhone(self.tmp.name, self.bus, **kw)
        self.out, self.screen = io.StringIO(), io.StringIO()
        tool = mt.Tool(self.bus, self.phone, mt.Log(self.out, self.screen))
        tool.outgoing = True
        return tool

    def sent(self, method):
        return [c for c in self.bus.log if c[0] == "call" and c[2] == method]


class Masking(Base):
    def test_known_and_long_numbers(self):
        log = mt.Log(io.StringIO(), io.StringIO())
        log.secret("1234")
        log.secret(NUMBER)
        text = log.mask(f"pin 1234 to {NUMBER} imei {IMEI} iccid {ICCID} 600100200 rssi 60")
        for private in ("1234", "600100200", IMEI, ICCID):
            self.assertNotIn(private, text)
        self.assertIn("rssi 60", text)

    def test_spaced_and_partial_number(self):
        log = mt.Log(io.StringIO(), io.StringIO())
        log.secret("+48 600 100 200")
        self.assertNotIn("600100200", log.mask("call from 0048600100200"))
        self.assertNotIn("100 200", log.mask("to +48 600 100 200"))

    def test_kernel_time_and_versions_stay(self):
        log = mt.Log(io.StringIO(), io.StringIO())
        line = "[   12.345678] ssi 48058000.ssi-controller: V 11.2011"
        self.assertEqual(log.mask(line), line)

    def test_no_private_data_in_any_mode(self):
        bus = FakeBus()
        bus.inbox = [("secret words", {"Sender": NUMBER})]
        t = self.make(bus, answers=["y", NUMBER, "y", "internet", ""], secrets=["1234", ""])
        t.run("sms")
        t.run("data")
        for private in (IMEI, IMSI, ICCID, NUMBER, "600100200", "1234", "secret words"):
            self.assertNotIn(private, self.out.getvalue())


class Pin(Base):
    def test_right_pin_clears_the_marker(self):
        t = self.make(answers=["y"], secrets=["1234"])
        self.assertTrue(t.run("sim"))
        self.assertEqual(len(self.sent("EnterPin")), 1)
        self.assertFalse(self.phone.marker.exists())

    def test_wrong_pin_is_tried_once_and_blocks_the_next_run(self):
        t = self.make(answers=["y"], secrets=["9999", "9998"])
        self.assertFalse(t.run("sim"))
        self.assertEqual(len(self.sent("EnterPin")), 1)
        self.assertTrue(self.phone.marker.exists())
        self.phone.answers = ["y"]
        self.assertFalse(t.run("sim"))
        self.assertEqual(len(self.sent("EnterPin")), 1)
        self.assertEqual(self.phone.line, 0)

    def test_marker_is_there_before_the_attempt(self):
        t = self.make(answers=["y"], secrets=["1234"])
        seen = []
        real = self.bus.call
        self.bus.call = lambda *a: (a[2] == "EnterPin" and seen.append(self.phone.marker.exists()),
                                    real(*a))[1]
        t.run("sim")
        self.assertEqual(seen, [True])

    def test_bad_format_never_reaches_the_sim(self):
        for bad in ("", "123", "12a4", "123456789", "１２３４"):
            t = self.make(answers=["y"], secrets=[bad])
            self.assertFalse(t.run("sim"))
            self.assertEqual(self.sent("EnterPin"), [])
            self.assertFalse(self.phone.marker.exists())

    def test_owner_must_confirm_three_attempts(self):
        t = self.make(answers=["n"], secrets=["1234"])
        self.assertFalse(t.run("sim"))
        self.assertEqual(self.sent("EnterPin"), [])

    def test_reported_low_retries_refused(self):
        bus = FakeBus()
        bus.p[M, mt.SIM]["Retries"] = {"pin": 2}
        t = self.make(bus, answers=["y"], secrets=["1234"])
        self.assertFalse(t.run("sim"))
        self.assertEqual(self.sent("EnterPin"), [])

    def test_puk_is_never_handled(self):
        t = self.make(FakeBus(required="puk"), answers=["y"], secrets=["1234"])
        self.assertFalse(t.run("sim"))
        self.assertEqual(self.sent("EnterPin"), [])

    def test_no_sim(self):
        t = self.make(FakeBus(sim=False))
        self.assertFalse(t.run("sim"))
        self.assertTrue(t.run("probe"))


class Radio(Base):
    def test_low_battery_never_goes_online(self):
        for mode in ("network", "sms", "data", "call"):
            t = self.make(FakeBus(required="none"), answers=[NUMBER] * 4, battery=49)
            self.assertFalse(t.run(mode))
            self.assertNotIn(("set", mt.MODEM, "Online", True), self.bus.log)

    def test_unknown_battery_counts_as_low(self):
        t = self.make(FakeBus(required="none"), battery=None)
        self.assertFalse(t.run("network"))

    def test_2g_once_online_and_data_off(self):
        t = self.make(FakeBus(required="none"))
        self.assertTrue(t.run("network"))
        log = self.bus.log
        gsm = log.index(("set", mt.RADIO, "TechnologyPreference", "gsm"))
        online = log.index(("set", mt.MODEM, "Online", True))
        off = log.index(("set", mt.CONN, "Powered", False))
        self.assertTrue(online < off < gsm)
        self.assertFalse(self.bus.p[M, mt.CONN]["Attached"])

    def test_2g_is_not_set_again(self):
        bus = FakeBus(required="none")
        bus.p[M, mt.RADIO]["TechnologyPreference"] = "gsm"
        self.assertTrue(self.make(bus).run("network"))
        self.assertNotIn(("set", mt.RADIO, "TechnologyPreference", "gsm"), self.bus.log)

    def test_roaming_is_not_accepted(self):
        bus = FakeBus(required="none")
        bus.p[M, mt.NET]["Status"] = "roaming"
        self.assertFalse(self.make(bus).run("network"))

    def test_not_registered_fails(self):
        bus = FakeBus(required="none")
        bus.p[M, mt.NET]["Status"] = "searching"
        self.assertFalse(self.make(bus).run("network"))


class Numbers(Base):
    def test_short_and_emergency_refused(self):
        for bad in ("112", "911", "999", "08", "118118", "*100#", "+112", "1 1 2", "", "abc",
                    "00112", "++48600100200"):
            self.assertIsNone(mt.phone_number(bad), bad)

    def test_normal_accepted(self):
        self.assertEqual(mt.phone_number("+48 600-100-200"), "+48600100200")
        self.assertEqual(mt.phone_number("600100200"), "600100200")

    def test_nothing_sent_or_dialled(self):
        for mode in ("sms", "call"):
            t = self.make(FakeBus(required="none"), answers=["112"] * 3)
            self.assertFalse(t.run(mode))
            self.assertEqual(self.sent("Dial") + self.sent("SendMessage"), [])


class Data(Base):
    def test_fetch_then_everything_off(self):
        t = self.make(FakeBus(required="none"), answers=["internet", ""], secrets=[""])
        self.assertTrue(t.run("data"))
        self.assertEqual(self.phone.fetched, ["gprs0"])
        self.assertEqual(self.phone.address, ("gprs0", "10.1.2.3"))
        self.assertNotIn("10.1.2.3", self.out.getvalue())
        self.assertEqual(self.bus.log[-1][0:3], ("set", mt.MODEM, "Powered"))
        self.assertIn(("set", mt.CTX, "Active", False), self.bus.log)
        self.assertFalse(self.bus.p[M, mt.CONN]["Powered"])
        self.assertNotIn(("set", mt.CONN, "RoamingAllowed", True), self.bus.log)

    def test_failed_fetch_still_cleans_up(self):
        t = self.make(FakeBus(required="none"), answers=["internet", ""], secrets=[""])

        def broken(ifname):
            raise OSError("timed out")
        self.phone.fetch = broken
        self.assertFalse(t.run("data", keep=True))
        self.assertIn("timed out", self.out.getvalue())
        self.assertIn(("set", mt.CTX, "Active", False), self.bus.log)
        self.assertFalse(self.bus.p[M, mt.CONN]["Powered"])

    def test_changed_default_route_fails(self):
        t = self.make(FakeBus(required="none"), answers=["internet", ""], secrets=[""])

        def steal(ifname):
            self.phone.default_route = "default dev gprs0"
            return 20000
        self.phone.fetch = steal
        self.assertFalse(t.run("data"))
        self.assertIn("default route changed", self.out.getvalue())

    def test_active_context_beforehand_fails(self):
        bus = FakeBus(required="none")
        bus.p["/old", mt.CTX] = {"Active": True, "Settings": {}}
        t = self.make(bus, answers=["internet", ""], secrets=[""])
        self.assertFalse(t.run("data"))
        self.assertIn("already open", self.out.getvalue())
        self.assertEqual(self.phone.fetched, [])


class Off(Base):
    def test_off_after_every_mode(self):
        for mode in ("probe", "network"):
            t = self.make(FakeBus(required="none"))
            t.run(mode)
            self.assertEqual((self.phone.line, self.phone.running), (0, False))

    def test_off_after_an_exception(self):
        t = self.make()

        def broken(*a):
            raise KeyboardInterrupt
        self.bus.props = broken
        self.assertFalse(t.run("probe"))
        self.assertEqual((self.phone.line, self.phone.running), (0, False))

    def test_keep(self):
        t = self.make(FakeBus(required="none"))
        self.assertTrue(t.run("network", keep=True))
        self.assertEqual((self.phone.line, self.phone.running), (1, True))

    def test_line_still_high_is_a_failure(self):
        t = self.make()

        def stuck():
            self.phone.running = False
        self.phone.stop = stuck
        self.assertFalse(t.run("probe"))

    def test_call_hangs_up_when_it_fails(self):
        t = self.make(FakeBus(required="none"), answers=[NUMBER])
        real = self.bus.props

        def dropped(path, iface):
            if iface == mt.CALL:
                return {"State": "dialing"}
            return real(path, iface)
        self.bus.props = dropped
        self.assertFalse(t.run("call", keep=True))
        self.assertTrue(self.sent("HangupAll"))

    def test_calls_both_ways(self):
        bus = FakeBus(required="none")
        bus.after = 2       # rings at the second look
        t = self.make(bus, answers=[NUMBER])
        self.assertTrue(t.run("call"), self.out.getvalue())
        self.assertEqual(self.sent("Dial")[0][3], NUMBER)
        self.assertEqual(len(self.sent("Dial")), 1)
        self.assertEqual(len(self.sent("Answer")), 1)
        order = [c[2] for c in self.bus.log if c[0] == "call"]
        self.assertLess(order.index("Answer"), order.index("Dial"))
        self.assertEqual(self.bus.call(M, mt.CALLS, "GetCalls"), [])
        self.assertNotIn("700200300", self.out.getvalue())

    def test_answered_outgoing_call_hangs_up_at_once(self):
        bus = FakeBus(required="none")
        bus.after, bus.dialled = 2, "active"
        t = self.make(bus, answers=[NUMBER])
        self.assertFalse(t.run("call", keep=True))
        self.assertEqual(self.bus.log[-2][2], "HangupAll")

    def test_sms_both_ways(self):
        for state, good in (("sent", True), ("failed", False), ("pending", False)):
            bus = FakeBus(required="none")
            bus.inbox, bus.sent_state = [("hi", {"Sender": NUMBER})], state
            t = self.make(bus, answers=[NUMBER, "y"])
            self.assertEqual(t.run("sms"), good, state)
            self.assertEqual(len(self.sent("SendMessage")), 1)

    def test_nothing_outgoing_unless_asked(self):
        for mode in ("sms", "call"):
            bus = FakeBus(required="none")
            bus.inbox, bus.after = [("hi", {"Sender": NUMBER})], 2
            t = self.make(bus)
            t.outgoing = False
            self.assertTrue(t.run(mode), self.out.getvalue())
            self.assertEqual(self.sent("Dial") + self.sent("SendMessage"), [])

    def test_nothing_outgoing_when_incoming_fails(self):
        for mode in ("sms", "call"):
            t = self.make(FakeBus(required="none"), answers=[NUMBER])
            self.assertFalse(t.run(mode))
            self.assertEqual(self.sent("Dial") + self.sent("SendMessage"), [])

    def test_idle_restores_charging(self):
        t = self.make(answers=["y"])
        self.assertTrue(t.run("idle"))
        self.assertTrue(self.phone.charge)
        self.assertIn("modem on: 50.0 mA", self.out.getvalue())
        self.assertIn("modem off again: 35.0 mA", self.out.getvalue())

        def broken():
            raise OSError("gauge")
        t = self.make(answers=["y"])
        self.phone.current_ma = broken
        self.assertFalse(t.run("idle"))
        self.assertTrue(self.phone.charge)

    def test_idle_needs_consent(self):
        t = self.make(answers=["n"])
        self.assertFalse(t.run("idle"))
        self.assertFalse(hasattr(self.phone, "charge"))

    def test_sms_late(self):
        bus = FakeBus(required="none")
        bus.inbox = [("hi", {"Sender": NUMBER})]
        self.assertTrue(self.make(bus).run("sms-late"))
        self.assertGreaterEqual(self.phone.now, mt.LATE)
        self.assertFalse(self.make(FakeBus(required="none")).run("sms-late"))

    def test_cycle_counts(self):
        t = self.make()
        self.assertTrue(t.run("cycle", count=3))
        ups = [c for c in self.bus.log if c == ("set", mt.MODEM, "Powered", True)]
        self.assertEqual(len(ups), 3)


def rows(per_second=50, seconds=60, fill=40, code=0, first=1003.0, **more):
    """The service's journal during a call answered after 3 s."""
    out = []
    for i in range(1, seconds // 5 + 1):
        n = per_second * 5 * i
        row = {"state": "sound", "rate": 8000, "dl": n, "ul": n, "dl_dropped": 0, "dl_silent": 2,
               "ul_dropped": 0, "ul_silent": 3, "dl_peak_db": -12.0, "ul_peak_db": -20.0,
               "fill_ms": fill, "ul_failed": 0, "timing": 1, "resets": 0}
        row.update(more)
        out.append((first + 5 * i, json.dumps(row)))
    return out + [(first + seconds + 1, f"n9-callpipe exit code {code}")]


class CallSound(Base):
    def call(self, journal, ring=2, **phone):
        bus = FakeBus(required="none")
        bus.after = ring
        t = self.make(bus)
        t.outgoing = False
        self.phone.journal = journal
        for name, value in phone.items():
            setattr(self.phone, name, value)
        return t.run("call-sound")

    def test_good_call(self):
        self.assertTrue(self.call(rows()), self.out.getvalue())
        self.assertEqual((len(self.sent("Answer")), len(self.sent("Dial"))), (1, 0))
        self.assertGreaterEqual(self.phone.now, 60)
        self.assertNotIn("700200300", self.out.getvalue())

    def test_bad_calls(self):
        for why, args in (("slow", {"per_second": 44}), ("fast", {"per_second": 56}), ("late", {"fill": 101}),
                          ("exit", {"code": 3})):
            with self.subTest(why):
                self.assertFalse(self.call(rows(**args)))

    def test_lost_sound(self):
        """Headphones, 2026-12-29: 50 frames a second at the modem, nearly all dropped before the output."""
        def losing(key, share):
            out = []
            for t, text in rows():
                if text.startswith("{"):
                    row = json.loads(text)
                    row[key] = int(row["dl"] * share)
                    text = json.dumps(row)
                out.append((t, text))
            return out
        for key in ("dl_dropped", "dl_silent", "ul_dropped", "ul_silent"):
            with self.subTest(key):
                self.assertFalse(self.call(losing(key, 0.8)))
                self.assertTrue(self.call(losing(key, 0.05)))

    def test_uplink_alone_can_fail(self):
        journal = [(t, text.replace('"ul": ', '"ul": 0, "x": ')) for t, text in rows()]
        self.assertFalse(self.call(journal))

    def test_no_sound_at_all(self):
        self.assertFalse(self.call([]))

    def test_nobody_calls(self):
        self.assertFalse(self.call(rows(), ring=0))

    def test_link_left_open_or_wrong_output_afterwards(self):
        self.assertFalse(self.call(rows(), users=["1234"]))
        self.assertFalse(self.call(rows(), speaker="Earpiece"))

    def test_older_calls_in_the_journal_do_not_count(self):
        self.assertFalse(self.call(rows(first=900.0)))

    def test_other_side_hangs_up(self):
        for after, good in ((20, True), (5, False)):
            with self.subTest(after):
                bus = FakeBus(required="none")
                bus.after = 2
                t = self.make(bus)
                t.outgoing = False
                self.phone.journal = rows(seconds=20)
                props, answered = bus.props, []

                def until(path, iface, bus=bus, props=props, answered=answered, after=after):
                    if iface == mt.CALL and self.sent("Answer"):
                        answered.append(self.phone.now)
                        if self.phone.now >= answered[0] + after:
                            bus.p.pop((path, iface), None)
                    return props(path, iface)
                bus.props = until
                self.assertEqual(t.run("call-sound"), good, self.out.getvalue())

    def test_outgoing_is_refused(self):
        t = self.make(FakeBus(required="none"), answers=[NUMBER])
        self.assertFalse(t.run("call-sound"))
        self.assertEqual([c for c in self.bus.log if c[0] == "set"] + self.sent("Dial"), [])


class Link(Base):
    def test_link(self):
        for result, good in (((0, "ramp: 100/100"), True), ((1, "ramp: 99/100"), False),
                             ((0, "ramp: 10/10"), False)):
            with self.subTest(result):
                t = self.make(FakeBus(sim=False))
                self.phone.ramp_result = result
                self.assertEqual(t.run("link"), good)
                self.assertIn(result[1], self.out.getvalue())
                self.assertEqual((self.phone.line, self.phone.running), (0, False))
                self.assertNotIn(("set", mt.MODEM, "Online", True), self.bus.log)


if __name__ == "__main__":
    unittest.main()
