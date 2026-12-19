"""Tests for scripts/wifi-nvs.py: python3 -I scripts/test_wifi_nvs.py -v"""
import importlib.util
import os
import struct
import sys
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
_spec = importlib.util.spec_from_file_location("wifi_nvs", os.path.join(HERE, "wifi-nvs.py"))
wifi_nvs = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(wifi_nvs)

BACKUP = os.path.join(HERE, "..", "backups", "n9-20261216-200141", "onenand",
                      "mtd1-config.nanddump")


def crc(data: bytes) -> int:
    """Reflected CRC-32, init 0, no final xor (independent of the module's own)."""
    c = 0
    for b in data:
        c ^= b
        for _ in range(8):
            c = (c >> 1) ^ (0xEDB88320 if c & 1 else 0)
    return c


def block(version: int, data: bytes, name: bytes = b"wlan-nvs-t1", bad_data_crc=False) -> bytes:
    hdr = b"ConF" + struct.pack("<BBH", 2, version, 0) + name.ljust(16, b"\0")
    dcrc = crc(data) ^ (1 if bad_data_crc else 0)
    hdr += struct.pack("<II", len(data), dcrc)
    hdr += struct.pack("<I", crc(hdr))
    return hdr + data


def nvs(fill: int) -> bytes:
    d = bytearray([fill]) * 912
    d[0:3] = b"\x01\x6d\x54"
    d[7:10] = b"\x01\x71\x54"
    return bytes(d)


def dump(*blocks: bytes) -> bytes:
    return b"".join(b"\xff" * 64 + b for b in blocks) + b"\xff" * 64


class ExtractTest(unittest.TestCase):
    def test_picks_highest_valid_version(self):
        d = dump(block(0, nvs(0x11)), block(1, nvs(0x22)))
        self.assertEqual(wifi_nvs.extract_nvs(d), nvs(0x22))

    def test_skips_bad_data_crc(self):
        d = dump(block(0, nvs(0x11)), block(1, nvs(0x22), bad_data_crc=True))
        self.assertEqual(wifi_nvs.extract_nvs(d), nvs(0x11))

    def test_ignores_other_names(self):
        d = dump(block(5, nvs(0x33), name=b"wlan-other"), block(0, nvs(0x11)))
        self.assertEqual(wifi_nvs.extract_nvs(d), nvs(0x11))

    def test_rejects_wrong_length(self):
        d = dump(block(0, nvs(0x11)[:800]))
        with self.assertRaises(ValueError):
            wifi_nvs.extract_nvs(d)

    def test_rejects_bad_magic_bytes(self):
        bad = b"\x00" * 912
        with self.assertRaises(ValueError):
            wifi_nvs.extract_nvs(dump(block(0, bad)))

    def test_rejects_no_block(self):
        with self.assertRaises(ValueError):
            wifi_nvs.extract_nvs(b"\xff" * 4096)

    def test_set_mac_layout(self):
        base = nvs(0)
        out = wifi_nvs.set_mac(base, bytes.fromhex("aabbccddeeff"))
        self.assertEqual(out[3:7], bytes.fromhex("ffeeddcc"))
        self.assertEqual(out[10:12], bytes.fromhex("bbaa"))
        changed = [i for i in range(912) if out[i] != base[i]]
        self.assertEqual(set(changed) - {3, 4, 5, 6, 10, 11}, set())
        self.assertEqual(len(out), 912)

    @unittest.skipUnless(os.path.exists(BACKUP), "CAL backup absent")
    def test_real_backup(self):
        with open(BACKUP, "rb") as f:
            data = wifi_nvs.extract_nvs(f.read())
        self.assertEqual(len(data), 912)
        self.assertEqual(data[7:10], b"\x01\x71\x54")


if __name__ == "__main__":
    unittest.main()
