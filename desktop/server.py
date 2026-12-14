import asyncio
import json
import base64
import os
import argparse
import sys
from datetime import datetime

try:
    import websockets
    from cryptography.hazmat.primitives.asymmetric import ec
    from cryptography.hazmat.primitives import hashes
    from cryptography.hazmat.primitives.kdf.hkdf import HKDF
    from cryptography.hazmat.primitives.ciphers.aead import AESGCM
    from cryptography.hazmat.primitives import serialization
except ImportError:
    print("Missing dependencies. Please install them:")
    print("pip install websockets cryptography")
    sys.exit(1)

# Basic state
CONNECTED_CLIENTS = set()
TRUST_STORE = {}  # device_id -> public_key_pem (in memory; cleared on restart)

# Server Identity
SERVER_ID = "DESKTOP-SERVER-001"
SERVER_NAME = "My Desktop"

server_private_key = ec.generate_private_key(ec.SECP256R1())
server_public_key = server_private_key.public_key()
def public_key_to_pem(public_key) -> str:
    """Wire format (docs/PROTOCOL.md): a "PUBLIC KEY" PEM block whose body is the
    65-byte uncompressed X9.62 point (0x04 || X || Y), as the Flutter app writes it."""
    raw = public_key.public_bytes(serialization.Encoding.X962,
                                  serialization.PublicFormat.UncompressedPoint)
    b64 = base64.b64encode(raw).decode()
    lines = [b64[i:i + 64] for i in range(0, len(b64), 64)]
    return "-----BEGIN PUBLIC KEY-----\n" + "\n".join(lines) + "\n-----END PUBLIC KEY-----"


def load_public_pem(pem: str):
    """Accept the wire format (raw uncompressed point) and, for older clients, SPKI."""
    body = "".join(line.strip() for line in pem.splitlines()
                   if line.strip() and not line.startswith("-----"))
    try:
        raw = base64.b64decode(body, validate=True)
    except (ValueError, TypeError):
        raise ValueError("bad PEM body")
    if len(raw) == 65 and raw[0] == 4:
        return ec.EllipticCurvePublicKey.from_encoded_point(ec.SECP256R1(), raw)
    key = serialization.load_pem_public_key(pem.encode("utf-8"))
    if not isinstance(key, ec.EllipticCurvePublicKey):
        raise ValueError("not an EC key")
    return key


server_public_pem = public_key_to_pem(server_public_key)


def now_ms() -> int:
    return int(datetime.now().timestamp() * 1000)


def derive_session_key(their_public_pem: str, private_key=None) -> bytes:
    """ECDH (P-256) then HKDF-SHA256, no salt, no info, 32 bytes — same as the app."""
    their_public_key = load_public_pem(their_public_pem)
    shared_key = (private_key or server_private_key).exchange(ec.ECDH(), their_public_key)
    return HKDF(algorithm=hashes.SHA256(), length=32, salt=None, info=None).derive(shared_key)


def encrypt_payload(plaintext: bytes, key: bytes, nonce: bytes = None) -> str:
    """AES-256-GCM, no AAD. Wire form: base64(nonce) "." base64(ciphertext || tag)."""
    nonce = nonce or os.urandom(12)
    sealed = AESGCM(key).encrypt(nonce, plaintext, None)
    return base64.b64encode(nonce).decode() + "." + base64.b64encode(sealed).decode()


def decrypt_payload(payload: str, key: bytes) -> bytes:
    nonce_b64, sealed_b64 = payload.split(".")
    nonce = base64.b64decode(nonce_b64, validate=True)
    sealed = base64.b64decode(sealed_b64, validate=True)
    if len(nonce) != 12:
        raise ValueError("nonce must be 12 bytes")
    return AESGCM(key).decrypt(nonce, sealed, None)


async def ask_operator(device_id: str, device_name: str) -> bool:
    """Ask at the terminal before trusting a new device."""
    answer = await asyncio.to_thread(
        input, f"[?] Pair with '{device_name}' ({device_id})? [y/N] ")
    return answer.strip().lower() in ("y", "yes")


def make_handler(approve=None):
    """Build a connection handler. `approve(device_id, name)` decides pairing;
    it may be sync or async. Default: ask the operator at the terminal.
    Message format: docs/PROTOCOL.md."""
    approve = approve or ask_operator

    async def error(websocket, code):
        await websocket.send(json.dumps({"type": "error", "error": code}))

    async def handler(websocket):
        print(f"[+] Client connected from {websocket.remote_address}")
        session_key = None
        client_id = None

        async def reply(msg, encrypted):
            """Answer in kind: encrypted envelope when the request came encrypted."""
            if encrypted:
                msg = {"type": "encrypted", "deviceId": SERVER_ID,
                       "payload": encrypt_payload(json.dumps(msg).encode("utf-8"), session_key)}
            await websocket.send(json.dumps(msg))

        try:
            async for message in websocket:
                try:
                    if isinstance(message, bytes):  # app builds before protocol v1 sent binary frames
                        message = message.decode("utf-8")
                    data = json.loads(message)
                except (ValueError, TypeError):
                    await error(websocket, "bad_json")
                    continue
                if not isinstance(data, dict):
                    await error(websocket, "bad_message")
                    continue

                encrypted = False
                if data.get("type") == "encrypted":
                    if not session_key:
                        await error(websocket, "not_paired")
                        continue
                    try:
                        data = json.loads(decrypt_payload(data["payload"], session_key).decode("utf-8"))
                        if not isinstance(data, dict) or not isinstance(data.get("type"), str):
                            raise ValueError("inner message has no type")
                    except Exception:
                        # covers bad base64, missing fields and a failed GCM tag
                        await error(websocket, "decrypt_failed")
                        continue
                    encrypted = True
                msg_type = data.get("type")

                if msg_type == "pairRequest" and not encrypted:
                    device_id = data.get("deviceId")
                    name = str(data.get("deviceName") or "unknown device")
                    their_pem = data.get("publicKeyPem")
                    if not isinstance(device_id, str) or not device_id or not isinstance(their_pem, str):
                        await error(websocket, "bad_pair_request")
                        continue
                    try:
                        key = derive_session_key(their_pem)
                    except (ValueError, TypeError):
                        await error(websocket, "bad_pair_request")
                        continue
                    ok = approve(device_id, name)
                    if asyncio.iscoroutine(ok):
                        ok = await ok
                    if not ok:
                        print(f"[-] Pairing with {device_id} rejected")
                        await reply({"type": "pairConfirm", "deviceId": SERVER_ID,
                                     "timestamp": now_ms(), "accepted": False,
                                     "serverPublicKeyPem": ""}, False)
                        continue
                    session_key, client_id = key, device_id
                    TRUST_STORE[client_id] = their_pem
                    await reply({"type": "pairConfirm", "deviceId": SERVER_ID,
                                 "timestamp": now_ms(), "accepted": True,
                                 "serverPublicKeyPem": server_public_pem}, False)
                    print(f"[<] Paired with {client_id}")
                    CONNECTED_CLIENTS.add(websocket)

                elif msg_type == "heartbeat":
                    await reply({"type": "heartbeat", "deviceId": SERVER_ID,
                                 "timestamp": now_ms(), "latencyMs": 0}, encrypted)

                elif msg_type == "disconnect":
                    break

                elif encrypted:
                    print(f"[*] Decrypted inner message from {client_id}: {msg_type}")
                    # Echo back for testing
                    await reply({"type": "clipboardSync", "deviceId": SERVER_ID,
                                 "timestamp": now_ms(),
                                 "content": f"Echo from server: received {msg_type}",
                                 "format": "text/plain", "sourceTag": "desktop-echo",
                                 "direction": "desktop_to_android"}, True)

                elif not isinstance(msg_type, str):
                    await error(websocket, "bad_message")

                else:
                    # anything else must travel inside an encrypted envelope
                    await error(websocket, "encryption_required" if session_key else "not_paired")

        except websockets.exceptions.ConnectionClosed:
            print(f"[-] Client {websocket.remote_address} disconnected.")
        finally:
            CONNECTED_CLIENTS.discard(websocket)

    return handler


async def main():
    parser = argparse.ArgumentParser(description="SyncBridge Minimal Desktop Server")
    parser.add_argument("--host", default="0.0.0.0", help="Host IP to bind to")
    parser.add_argument("--port", type=int, default=8765, help="Port to bind to")
    parser.add_argument("--auto-accept", action="store_true",
                        help="Trust every pairing request without asking (testing only)")
    args = parser.parse_args()

    print("=" * 40)
    print(f"Server Identity: {SERVER_ID}")
    print(f"Public Key:\n{server_public_pem}")
    print("=" * 40)
    if args.auto_accept:
        print("[!] --auto-accept: any device on the network can pair. Testing only.")
    approve = (lambda *_: True) if args.auto_accept else None

    print(f"[*] Starting SyncBridge server on ws://{args.host}:{args.port}")
    async with websockets.serve(make_handler(approve), args.host, args.port):
        await asyncio.Future()  # run forever

if __name__ == "__main__":
    asyncio.run(main())
