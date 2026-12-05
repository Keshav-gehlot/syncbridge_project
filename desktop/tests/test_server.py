"""End-to-end tests for desktop/server.py over a real local WebSocket."""
import asyncio
import json
import os
import sys

import pytest
import websockets
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import ec
from cryptography.hazmat.primitives.kdf.hkdf import HKDF

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import server  # noqa: E402


class Client:
    def __init__(self):
        self.key = ec.generate_private_key(ec.SECP256R1())
        self.pem = self.key.public_key().public_bytes(
            serialization.Encoding.PEM, serialization.PublicFormat.SubjectPublicKeyInfo).decode()

    def session_key(self, server_pem):
        peer = serialization.load_pem_public_key(server_pem.encode())
        shared = self.key.exchange(ec.ECDH(), peer)
        return HKDF(algorithm=hashes.SHA256(), length=32, salt=None, info=None).derive(shared)


def run(coro):
    return asyncio.run(coro)


async def with_server(fn, **kw):
    server.TRUST_STORE.clear()
    async with websockets.serve(server.make_handler(**kw), "127.0.0.1", 0) as srv:
        port = srv.sockets[0].getsockname()[1]
        async with websockets.connect(f"ws://127.0.0.1:{port}") as ws:
            return await fn(ws)


def pair_msg(c, device_id="phone-1"):
    return json.dumps({"type": "pair_request", "deviceId": device_id,
                       "deviceName": "Test phone", "publicKeyPem": c.pem})


def test_pair_and_encrypted_round_trip():
    c = Client()

    async def flow(ws):
        await ws.send(pair_msg(c))
        confirm = json.loads(await ws.recv())
        assert confirm["type"] == "pair_confirm" and confirm["accepted"] is True
        key = c.session_key(confirm["serverPublicKeyPem"])
        inner = json.dumps({"type": "clipboard_update", "content": "hi"}).encode()
        await ws.send(json.dumps({"type": "encrypted_payload", "deviceId": "phone-1",
                                  "payload": server.encrypt_payload(inner, key)}))
        reply = json.loads(await ws.recv())
        return json.loads(server.decrypt_payload(reply["payload"], key))

    out = run(with_server(flow, approve=lambda dev_id, name: True))
    assert out["type"] == "clipboard_update"
    assert "clipboard_update" in out["content"]
    assert "phone-1" in server.TRUST_STORE


def test_pairing_rejected_without_approval():
    c = Client()

    async def flow(ws):
        await ws.send(pair_msg(c))
        return json.loads(await ws.recv())

    reply = run(with_server(flow, approve=lambda dev_id, name: False))
    assert reply["type"] == "pair_confirm" and reply["accepted"] is False
    assert "serverPublicKeyPem" not in reply
    assert server.TRUST_STORE == {}


def test_tampered_ciphertext_is_rejected_and_connection_survives():
    c = Client()

    async def flow(ws):
        await ws.send(pair_msg(c))
        key = c.session_key(json.loads(await ws.recv())["serverPublicKeyPem"])
        p = server.encrypt_payload(b'{"type":"x"}', key)
        p["tag"] = server.base64.b64encode(b"\x00" * 16).decode()
        await ws.send(json.dumps({"type": "encrypted_payload", "payload": p}))
        err = json.loads(await ws.recv())
        await ws.send(json.dumps({"type": "heartbeat"}))
        return err, json.loads(await ws.recv())

    err, hb = run(with_server(flow, approve=lambda *_: True))
    assert err == {"type": "error", "error": "decrypt_failed"}
    assert hb["type"] == "heartbeat_ack"


@pytest.mark.parametrize("raw,code", [
    ("not json", "bad_json"),
    ('["a list"]', "bad_message"),
    ('{"type":"pair_request","deviceId":"x"}', "bad_pair_request"),
    ('{"type":"pair_request","deviceId":"x","publicKeyPem":"garbage"}', "bad_pair_request"),
    ('{"type":"encrypted_payload","payload":{}}', "not_paired"),
])
def test_malformed_input_gets_error_not_crash(raw, code):
    async def flow(ws):
        await ws.send(raw)
        err = json.loads(await ws.recv())
        await ws.send(json.dumps({"type": "heartbeat"}))
        return err, json.loads(await ws.recv())

    err, hb = run(with_server(flow, approve=lambda *_: True))
    assert err == {"type": "error", "error": code}
    assert hb["type"] == "heartbeat_ack"
