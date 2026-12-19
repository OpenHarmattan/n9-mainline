#!/usr/bin/env python3
"""Turn the N9's CAL `wlan-nvs-t1` block into a wl127x NVS file for mainline wlcore.

Usage: wifi-nvs.py CAL_DUMP OUT [--mac XX:XX:XX:XX:XX:XX]

Reads a CAL partition dump on the host (never the phone). A CAL block is:
  b"ConF", u8 header version, u8 block version, u16 flags, name[16] (NUL padded),
  u32 length, u32 data CRC, u32 header CRC (over bytes 0-31), data at +36; little endian.
Both CRCs are reflected CRC-32 (0xEDB88320), init 0, no final xor.
The highest block version whose CRCs pass wins. --mac writes a MAC where wlcore reads it
(NVS bytes 3-6 and 10-11); without it wlcore uses the chip's fuse MAC if the bytes are zero.
"""
import struct
import sys
from typing import NamedTuple

NAME = b"wlan-nvs-t1"
NVS_LEN = 912
HDR_LEN = 36


class Block(NamedTuple):
    offset: int
    version: int
    data: bytes


def _crc_table():
    t = []
    for i in range(256):
        c = i
        for _ in range(8):
            c = (c >> 1) ^ (0xEDB88320 if c & 1 else 0)
        t.append(c)
    return t


_TABLE = _crc_table()


def cal_crc(data: bytes) -> int:
    c = 0
    for b in data:
        c = (c >> 8) ^ _TABLE[(c ^ b) & 0xFF]
    return c


def find_blocks(dump: bytes, name: bytes = NAME) -> list:
    """Every block called `name` whose header and data CRCs pass."""
    found = []
    pos = dump.find(b"ConF")
    while pos != -1:
        hdr = dump[pos:pos + HDR_LEN]
        if len(hdr) == HDR_LEN:
            _, version, _ = struct.unpack_from("<BBH", hdr, 4)
            bname = hdr[8:24].rstrip(b"\0")
            length, dcrc, hcrc = struct.unpack_from("<III", hdr, 24)
            data = dump[pos + HDR_LEN:pos + HDR_LEN + length]
            if (bname == name and cal_crc(hdr[:32]) == hcrc and len(data) == length
                    and cal_crc(data) == dcrc):
                found.append(Block(pos, version, data))
        pos = dump.find(b"ConF", pos + 1)
    return found


def extract_nvs(dump: bytes) -> bytes:
    blocks = find_blocks(dump)
    if not blocks:
        raise ValueError("no valid %s block" % NAME.decode())
    data = max(blocks, key=lambda b: b.version).data
    if len(data) != NVS_LEN:
        raise ValueError("%s is %d bytes, wlcore wants %d" % (NAME.decode(), len(data), NVS_LEN))
    if data[0:3] != b"\x01\x6d\x54" or data[7:10] != b"\x01\x71\x54":
        raise ValueError("%s does not start with the two MAC register writes" % NAME.decode())
    return data


def set_mac(nvs: bytes, mac: bytes) -> bytes:
    """Put `mac` where wlcore_main.c reads it: oui = [11][10][6], nic = [5][4][3]."""
    if len(mac) != 6:
        raise ValueError("MAC must be 6 bytes")
    out = bytearray(nvs)
    out[3], out[4], out[5], out[6] = mac[5], mac[4], mac[3], mac[2]
    out[10], out[11] = mac[1], mac[0]
    return bytes(out)


def main(argv):
    args = argv[1:]
    mac = None
    if "--mac" in args:
        i = args.index("--mac")
        try:
            mac = bytes.fromhex(args[i + 1].replace(":", ""))
        except (IndexError, ValueError):
            mac = b""
        del args[i:i + 2]
    if len(args) != 2:
        print(__doc__.strip().splitlines()[2], file=sys.stderr)
        return 1
    try:
        with open(args[0], "rb") as f:
            nvs = extract_nvs(f.read())
        if mac is not None:
            nvs = set_mac(nvs, mac)
    except (OSError, ValueError) as e:
        print("wifi-nvs: %s" % e, file=sys.stderr)
        return 1
    with open(args[1], "wb") as f:
        f.write(nvs)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
