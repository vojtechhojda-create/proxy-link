#!/usr/bin/env python3
"""
Referenční ověření návrhu handshaku (fáze 3), NE produkční kód.
Noise_XXpsk3_25519_ChaChaPoly_SHA256, psk = HKDF-SHA256(token), otisk klíče z qr kontroluje iniciátor
po zprávě 2 (dřív, než pošle zprávu 3 s důkazem znalosti tokenu).
Použití: pip install noiseprotocol cryptography ; python scripts/noise_prototype.py
Knihovna noiseprotocol je jen testovací nástroj; volba knihovny pro aplikaci zůstává otevřená.
"""
import base64, hashlib, hmac, secrets
from cryptography.hazmat.primitives.asymmetric.x25519 import X25519PrivateKey
from cryptography.hazmat.primitives import serialization
from noise.connection import NoiseConnection, Keypair

NAME = b"Noise_XXpsk3_25519_ChaChaPoly_SHA256"
INFO = b"proxylink/v1/pairing-psk"


def b32(b): return base64.b32encode(b).decode().rstrip("=")


def hkdf_psk(token: str) -> bytes:
    prk = hmac.new(b"\x00" * 32, token.encode("ascii"), hashlib.sha256).digest()      # extract, prázdná sůl
    return hmac.new(prk, INFO + b"\x01", hashlib.sha256).digest()                      # expand, 32 B


def keypair():
    k = X25519PrivateKey.generate()
    priv = k.private_bytes(serialization.Encoding.Raw, serialization.PrivateFormat.Raw, serialization.NoEncryption())
    pub = k.public_key().public_bytes(serialization.Encoding.Raw, serialization.PublicFormat.Raw)
    return priv, pub


def fingerprint(pub: bytes) -> str: return b32(hashlib.sha256(pub).digest())


def endpoint(initiator, priv, psk):
    c = NoiseConnection.from_name(NAME)
    (c.set_as_initiator if initiator else c.set_as_responder)()
    c.set_keypair_from_private_bytes(Keypair.STATIC, priv)
    c.set_psks(psk)
    c.start_handshake()
    return c


def run(token_resp, token_init, fp_in_qr, tamper=None):
    """Vrací (výsledek, detail). Responder = zobrazuje qr, iniciátor = skenuje."""
    r_priv, r_pub = keypair(); i_priv, i_pub = keypair()
    fp_qr = fp_in_qr(r_pub)
    resp, init = endpoint(False, r_priv, hkdf_psk(token_resp)), endpoint(True, i_priv, hkdf_psk(token_init))
    m1 = init.write_message(b"")
    resp.read_message(m1)
    m2 = resp.write_message(b"")
    init.read_message(m2)
    if fingerprint(init.noise_protocol.handshake_state.rs.public_bytes) != fp_qr:
        return "iniciátor přeruší po zprávě 2", "neshoda otisku, zpráva 3 se neodešle"
    m3 = init.write_message("Telefon Vojty".encode())
    if tamper: m3 = tamper(m3)
    try:
        name = resp.read_message(m3).decode()
    except Exception as e:
        return "responder odmítne zprávu 3", type(e).__name__
    # po handshaku: šifrovaný přenos oběma směry
    assert init.handshake_finished and resp.handshake_finished
    ct = init.encrypt(b"ahoj"); assert resp.decrypt(ct) == b"ahoj"
    ct = resp.encrypt(b"zpet"); assert init.decrypt(ct) == b"zpet"
    return "spárováno", f"název zařízení v šifrované zprávě 3: {name}"


def main():
    tok = b32(secrets.token_bytes(16)); bad = b32(secrets.token_bytes(16))
    good_fp = lambda pub: fingerprint(pub)
    results = []
    results.append(("správný token a otisk", *run(tok, tok, good_fp)))
    results.append(("špatný token", *run(tok, bad, good_fp)))
    results.append(("podvržený klíč (otisk z qr nesouhlasí)", *run(tok, tok, lambda pub: fingerprint(keypair()[1]))))
    def flip(m): b = bytearray(m); b[-1] ^= 1; return bytes(b)
    results.append(("upravená zpráva 3", *run(tok, tok, good_fp, tamper=flip)))

    # opakování zprávy 3 proti nové relaci stejného zařízení
    r_priv, r_pub = keypair(); i_priv, _ = keypair(); psk = hkdf_psk(tok)
    r1, i1 = endpoint(False, r_priv, psk), endpoint(True, i_priv, psk)
    r1.read_message(i1.write_message(b"")); i1.read_message(r1.write_message(b""))
    m3 = i1.write_message(b"x")
    r2 = endpoint(False, r_priv, psk); r2.read_message(endpoint(True, i_priv, psk).write_message(b""))
    r2.write_message(b"")
    try:
        r2.read_message(m3); replay = "PŘIJATO (chyba!)"
    except Exception as e:
        replay = f"odmítnuto ({type(e).__name__})"
    results.append(("přehrání zprávy 3 do nové relace", "responder " + replay, ""))

    print("| případ | výsledek | detail |\n|---|---|---|")
    for r in results: print("| " + " | ".join(r) + " |")
    print("\npsk (ukázka odvození, token 'AAAAAAAAAAAAAAAAAAAAAAAAAA'):", hkdf_psk("A" * 26).hex())


if __name__ == "__main__":
    main()
