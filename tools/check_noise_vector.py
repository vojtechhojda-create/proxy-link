#!/usr/bin/env python3
"""Ověří noise_ref.py oficiálním vektorem XXpsk3 z cacophony (https://github.com/centromere/cacophony).
Použití: python tools/check_noise_vector.py <cacophony.txt nebo xxpsk3.json>"""
import json, sys, pathlib
sys.path.insert(0, str(pathlib.Path(__file__).parent))
from noise_ref import Handshake, NAME_PSK, NAME_XX

x = bytes.fromhex
src = json.load(open(sys.argv[1]))


def check(d):
    psk = bool(d.get("init_psks"))
    i = Handshake(True, x(d["init_static"]), x(d["init_psks"][0]) if psk else None, x(d["init_prologue"]), x(d["init_ephemeral"]))
    r = Handshake(False, x(d["resp_static"]), x(d["resp_psks"][0]) if psk else None, x(d["resp_prologue"]), x(d["resp_ephemeral"]))
    return d, i, r


def run(d, i, r):
    m = d["messages"]
    for k in range(3):
        w, rd = (i, r) if k % 2 == 0 else (r, i)
        ct = w.write(x(m[k]["payload"]))
        assert ct == x(m[k]["ciphertext"]), f"zpráva {k}: ciphertext nesouhlasí"
        assert rd.read(ct) == x(m[k]["payload"]), f"zpráva {k}: payload nesouhlasí"
    assert i.ss.h == x(d["handshake_hash"]) == r.ss.h, "handshake hash nesouhlasí"
    si, ri = i.split()[0], i.split()[1]; sr, rr = r.split()
    for k in range(3, len(m)):
        s, rcv = (si, rr) if k % 2 == 0 else (sr, ri)
        ct = s.encrypt(b"", x(m[k]["payload"]))
        assert ct == x(m[k]["ciphertext"]), f"transportní zpráva {k} nesouhlasí"
        assert rcv.decrypt(b"", ct) == x(m[k]["payload"])
    print(f"OK: {d['protocol_name']} shodné s oficiálním vektorem ({len(m)} zpráv, handshake hash souhlasí)")


vs = src["vectors"] if "vectors" in src else [src]
for name in (NAME_PSK, NAME_XX):
    v = next(v for v in vs if v["protocol_name"] == name.decode())
    run(*check(v))
