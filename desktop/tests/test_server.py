"""End-to-end tests for desktop/server.py over a real local WebSocket.

Wire format: docs/PROTOCOL.md. Shared vectors: protocol/fixtures/ (also checked
by test/protocol_fixtures_test.dart on the Flutter side).
"""
import asyncio
import json
import os
import pathlib
import re
import sys

import pytest
import websockets
from cryptography.hazmat.primitives import serialization
from cryptography.hazmat.primitives.asymmetric import ec

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import server  # noqa: E402

FIXTURES = pathlib.Path(__file__).resolve().parents[2] / "protocol" / "fixtures"
MESSAGES = json.loads((FIXTURES / "messages.json").read_text(encoding="utf-8"))
VECTORS = json.loads((FIXTURES / "crypto_vectors.json").read_text(encoding="utf-8"))


def fixture(type_, **match):
    return next(m for m in MESSAGES["messages"]
                if m["type"] == type_ and all(m[k] == v for k, v in match.items()))


class Client:
    """Speaks like the Flutter app: raw-point PEM, camelCase types."""

    def __init__(self, spki=False):
        self.key = ec.generate_private_key(ec.SECP256R1())
        if spki:
            self.pem = self.key.public_key().public_bytes(
                serialization.Encoding.PEM,
                serialization.PublicFormat.SubjectPublicKeyInfo).decode()
        else:
            self.pem = server.public_key_to_pem(self.key.public_key())

    def session_key(self, server_pem):
        return server.derive_session_key(server_pem, private_key=self.key)


def seal(inner, key):
    return json.dumps({"type": "encrypted", "deviceId": "phone-1",
                       "payload": server.encrypt_payload(json.dumps(inner).encode(), key)})


def open_(raw, key):
    env = json.loads(raw)
    assert env["type"] == "encrypted", env
    return json.loads(server.decrypt_payload(env["payload"], key))


def run(coro):
    return asyncio.run(coro)


async def with_server(fn, **kw):
    server.TRUST_STORE.clear()
    kw.setdefault("clipboard", server.Clipboard())
    if "receive_dir" not in kw:
        import tempfile
        kw["receive_dir"] = tempfile.mkdtemp(prefix="syncbridge-test-")
    async with websockets.serve(server.make_handler(**kw), "127.0.0.1", 0) as srv:
        port = srv.sockets[0].getsockname()[1]
        async with websockets.connect(f"ws://127.0.0.1:{port}") as ws:
            return await fn(ws)


def pair_msg(c, device_id="phone-1"):
    return json.dumps({"type": "pairRequest", "deviceId": device_id, "timestamp": 1,
                       "deviceName": "Test phone", "publicKeyPem": c.pem, "nonce": "n"})


def heartbeat():
    return {"type": "heartbeat", "deviceId": "phone-1", "timestamp": 1, "latencyMs": 0}


def test_pair_and_encrypted_round_trip():
    c = Client()

    async def flow(ws):
        await ws.send(pair_msg(c))
        confirm = json.loads(await ws.recv())
        key = c.session_key(confirm["serverPublicKeyPem"])
        await ws.send(seal(fixture("clipboardSync") | {"content": "hi"}, key))
        return confirm, open_(await ws.recv(), key)

    confirm, out = run(with_server(flow, approve=lambda dev_id, name: True))
    assert confirm["type"] == "pairConfirm" and confirm["accepted"] is True
    assert set(confirm) == set(fixture("pairConfirm", accepted=True))
    assert out["type"] == "clipboardSync"
    assert set(out) == set(fixture("clipboardSync"))
    assert out["content"] == "hi"      # the winning clipboard value comes back
    assert "phone-1" in server.TRUST_STORE


def test_server_public_key_uses_raw_point_pem_like_the_app():
    raw = server.base64.b64decode("".join(server.server_public_pem.splitlines()[1:-1]))
    assert len(raw) == 65 and raw[0] == 4


def test_legacy_spki_client_and_binary_frames_still_pair():
    c = Client(spki=True)

    async def flow(ws):
        await ws.send(pair_msg(c).encode("utf-8"))  # binary frame, as older app builds sent
        return json.loads(await ws.recv())

    confirm = run(with_server(flow, approve=lambda *_: True))
    assert confirm["accepted"] is True


def test_pairing_rejected_without_approval():
    c = Client()

    async def flow(ws):
        await ws.send(pair_msg(c))
        return json.loads(await ws.recv())

    reply = run(with_server(flow, approve=lambda dev_id, name: False))
    assert reply["type"] == "pairConfirm" and reply["accepted"] is False
    assert reply["serverPublicKeyPem"] == ""
    assert set(reply) == set(fixture("pairConfirm", accepted=False))
    assert server.TRUST_STORE == {}


def test_heartbeat_answered_in_kind():
    c = Client()

    async def flow(ws):
        await ws.send(json.dumps(heartbeat()))
        plain = json.loads(await ws.recv())
        await ws.send(pair_msg(c))
        key = c.session_key(json.loads(await ws.recv())["serverPublicKeyPem"])
        await ws.send(seal(heartbeat(), key))
        return plain, open_(await ws.recv(), key)

    plain, sealed = run(with_server(flow, approve=lambda *_: True))
    for hb in (plain, sealed):
        assert hb["type"] == "heartbeat"
        assert set(hb) == set(fixture("heartbeat"))


def test_plaintext_data_after_pairing_is_refused():
    c = Client()

    async def flow(ws):
        await ws.send(pair_msg(c))
        await ws.recv()
        await ws.send(json.dumps(fixture("clipboardSync")))
        return json.loads(await ws.recv())

    assert run(with_server(flow, approve=lambda *_: True)) == {
        "type": "error", "error": "encryption_required"}


def test_tampered_ciphertext_is_rejected_and_connection_survives():
    c = Client()

    async def flow(ws):
        await ws.send(pair_msg(c))
        key = c.session_key(json.loads(await ws.recv())["serverPublicKeyPem"])
        env = json.loads(seal(heartbeat(), key))
        nonce, sealed = env["payload"].split(".")
        raw = bytearray(server.base64.b64decode(sealed))
        raw[-1] ^= 1  # flip one tag bit
        env["payload"] = nonce + "." + server.base64.b64encode(bytes(raw)).decode()
        await ws.send(json.dumps(env))
        err = json.loads(await ws.recv())
        await ws.send(json.dumps(heartbeat()))
        return err, json.loads(await ws.recv())

    err, hb = run(with_server(flow, approve=lambda *_: True))
    assert err == {"type": "error", "error": "decrypt_failed"}
    assert hb["type"] == "heartbeat"


@pytest.mark.parametrize("raw,code", [
    ("not json", "bad_json"),
    ('["a list"]', "bad_message"),
    ('{"type": 5}', "bad_message"),
    ('{"type":"pairRequest","deviceId":"x"}', "bad_pair_request"),
    ('{"type":"pairRequest","deviceId":"x","publicKeyPem":"garbage"}', "bad_pair_request"),
    ('{"type":"encrypted","payload":"AAAA.AAAA"}', "not_paired"),
    ('{"type":"clipboardSync","content":"x"}', "not_paired"),
])
def test_malformed_input_gets_error_not_crash(raw, code):
    async def flow(ws):
        await ws.send(raw)
        err = json.loads(await ws.recv())
        await ws.send(json.dumps(heartbeat()))
        return err, json.loads(await ws.recv())

    err, hb = run(with_server(flow, approve=lambda *_: True))
    assert err == {"type": "error", "error": code}
    assert code in MESSAGES["errors"]
    assert hb["type"] == "heartbeat"


# --- shared fixtures (same files the Flutter tests read) ---

def scalar_key(hex_):
    return ec.derive_private_key(int(hex_, 16), ec.SECP256R1())


def test_crypto_vectors_key_agreement_both_directions():
    client = scalar_key(VECTORS["clientPrivateScalarHex"])
    desk = scalar_key(VECTORS["desktopPrivateScalarHex"])
    assert server.public_key_to_pem(client.public_key()) == VECTORS["clientPublicKeyPem"]
    assert server.public_key_to_pem(desk.public_key()) == VECTORS["desktopPublicKeyPem"]
    want = bytes.fromhex(VECTORS["sessionKeyHex"])
    assert server.derive_session_key(VECTORS["desktopPublicKeyPem"], private_key=client) == want
    assert server.derive_session_key(VECTORS["clientPublicKeyPem"], private_key=desk) == want


def test_crypto_vectors_payload():
    key = bytes.fromhex(VECTORS["sessionKeyHex"])
    payload = VECTORS["encryptedPayload"]
    assert server.decrypt_payload(payload, key).decode("utf-8") == VECTORS["plaintext"]
    nonce = server.base64.b64decode(payload.split(".")[0])
    assert server.encrypt_payload(VECTORS["plaintext"].encode("utf-8"), key, nonce=nonce) == payload
    assert MESSAGES["envelope"]["payload"] == payload


def test_every_error_code_the_server_sends_is_documented():
    src = pathlib.Path(server.__file__).read_text(encoding="utf-8")
    codes = set(re.findall(r'error\(websocket, "([a-z_]+)"\)', src))
    codes |= {"encryption_required", "not_paired"}  # the conditional one
    assert codes and codes <= set(MESSAGES["errors"])
