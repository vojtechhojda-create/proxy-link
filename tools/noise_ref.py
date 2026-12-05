#!/usr/bin/env python3
"""
Referenční implementace Noise_XXpsk3_25519_ChaChaPoly_SHA256 přesně podle specifikace (rev. 34),
struktura 1:1 odpovídá lib/pairing/noise/*.dart. Ověřena oficiálním testovacím vektorem (cacophony.txt),
viz tools/check_noise_vector.py. NENÍ součástí aplikace.
"""
import hashlib, hmac
from cryptography.hazmat.primitives.asymmetric.x25519 import X25519PrivateKey, X25519PublicKey
from cryptography.hazmat.primitives.ciphers.aead import ChaCha20Poly1305
from cryptography.hazmat.primitives import serialization

NAME_PSK = b"Noise_XXpsk3_25519_ChaChaPoly_SHA256"   # párování (token = psk)
NAME_XX = b"Noise_XX_25519_ChaChaPoly_SHA256"          # opětovné připojení spárovaných zařízení
NAME = NAME_PSK
PATTERN = [["e"], ["e", "ee", "s", "es"], ["s", "se"]]  # u psk3 se na konec zprávy 3 přidá token "psk"


def H(d): return hashlib.sha256(d).digest()
def hm(k, d): return hmac.new(k, d, hashlib.sha256).digest()


def hkdf(ck, ikm, n):
    t = hm(ck, ikm); o1 = hm(t, b"\x01"); o2 = hm(t, o1 + b"\x02")
    return (o1, o2) if n == 2 else (o1, o2, hm(t, o2 + b"\x03"))


def pub_of(priv):
    return X25519PrivateKey.from_private_bytes(priv).public_key().public_bytes(
        serialization.Encoding.Raw, serialization.PublicFormat.Raw)


def dh(priv, pub):
    return X25519PrivateKey.from_private_bytes(priv).exchange(X25519PublicKey.from_public_bytes(pub))


class CipherState:
    def __init__(self, k=None): self.k, self.n = k, 0
    def _nonce(self): return b"\x00" * 4 + self.n.to_bytes(8, "little")
    def encrypt(self, ad, pt):
        if self.k is None: return pt
        ct = ChaCha20Poly1305(self.k).encrypt(self._nonce(), pt, ad); self.n += 1; return ct
    def decrypt(self, ad, ct):
        if self.k is None: return ct
        pt = ChaCha20Poly1305(self.k).decrypt(self._nonce(), ct, ad); self.n += 1; return pt


class SymmetricState:
    def __init__(self, name):
        self.h = name.ljust(32, b"\x00") if len(name) <= 32 else H(name)
        self.ck = self.h; self.cs = CipherState()
    def mix_hash(self, d): self.h = H(self.h + d)
    def mix_key(self, ikm):
        self.ck, tk = hkdf(self.ck, ikm, 2); self.cs = CipherState(tk)
    def mix_key_and_hash(self, ikm):
        self.ck, th, tk = hkdf(self.ck, ikm, 3); self.mix_hash(th); self.cs = CipherState(tk)
    def encrypt_and_hash(self, pt):
        ct = self.cs.encrypt(self.h, pt); self.mix_hash(ct); return ct
    def decrypt_and_hash(self, ct):
        pt = self.cs.decrypt(self.h, ct); self.mix_hash(ct); return pt
    def split(self):
        a, b = hkdf(self.ck, b"", 2); return CipherState(a), CipherState(b)


class Handshake:
    def __init__(self, initiator, static_priv, psk, prologue=b"", ephemeral_priv=None):
        self.init, self.s, self.psk, self.e_fixed = initiator, static_priv, psk, ephemeral_priv
        self.use_psk = psk is not None
        self.pattern = [list(m) for m in PATTERN]
        if self.use_psk: self.pattern[2].append("psk")
        self.ss = SymmetricState(NAME_PSK if self.use_psk else NAME_XX); self.ss.mix_hash(prologue)
        self.e = self.re = self.rs = None; self.i = 0

    def _my_turn(self): return (self.i % 2 == 0) == self.init

    def write(self, payload=b""):
        assert self._my_turn() and self.i < 3
        out = b""
        for t in self.pattern[self.i]:
            if t == "e":
                self.e = self.e_fixed or X25519PrivateKey.generate().private_bytes(
                    serialization.Encoding.Raw, serialization.PrivateFormat.Raw, serialization.NoEncryption())
                ep = pub_of(self.e); out += ep; self.ss.mix_hash(ep)
                if self.use_psk: self.ss.mix_key(ep)   # jen v psk režimu
            elif t == "s": out += self.ss.encrypt_and_hash(pub_of(self.s))
            elif t == "psk": self.ss.mix_key_and_hash(self.psk)
            else: self.ss.mix_key(self._dh(t))
        out += self.ss.encrypt_and_hash(payload); self.i += 1
        return out

    def read(self, msg):
        assert not self._my_turn() and self.i < 3
        pos = 0
        for t in self.pattern[self.i]:
            if t == "e":
                self.re = msg[pos:pos + 32]; pos += 32; self.ss.mix_hash(self.re)
                if self.use_psk: self.ss.mix_key(self.re)
            elif t == "s":
                n = 48 if self.ss.cs.k is not None else 32
                self.rs = self.ss.decrypt_and_hash(msg[pos:pos + n]); pos += n
            elif t == "psk": self.ss.mix_key_and_hash(self.psk)
            else: self.ss.mix_key(self._dh(t))
        pt = self.ss.decrypt_and_hash(msg[pos:]); self.i += 1
        return pt

    def _dh(self, t):
        # prefix = iniciátor, druhé písmeno = responder; "es": e iniciátora, s responderu
        a, b = t[0], t[1]
        mine = {"e": self.e, "s": self.s}; theirs = {"e": self.re, "s": self.rs}
        init_side = (a == "e" and b == "e") or (a, b) in (("e", "s"), ("s", "e"), ("s", "s"))
        if self.init:   # moje je první písmeno
            return dh(mine[a], theirs[b])
        return dh(mine[b], theirs[a])

    def finished(self): return self.i == 3
    def split(self):
        c1, c2 = self.ss.split()
        return (c1, c2) if self.init else (c2, c1)   # (send, recv)
