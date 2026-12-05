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
server_public_pem = server_public_key.public_bytes(
    encoding=serialization.Encoding.PEM,
    format=serialization.PublicFormat.SubjectPublicKeyInfo
).decode('utf-8')


def now_ms() -> int:
    return int(datetime.now().timestamp() * 1000)


def derive_session_key(their_public_pem_bytes: bytes) -> bytes:
    their_public_key = serialization.load_pem_public_key(their_public_pem_bytes)
    shared_key = server_private_key.exchange(ec.ECDH(), their_public_key)
    # HKDF-SHA256 matching Dart
    derived_key = HKDF(
        algorithm=hashes.SHA256(),
        length=32,
        salt=None,
        info=None,
    ).derive(shared_key)
    return derived_key

def encrypt_payload(plaintext: bytes, key: bytes) -> dict:
    aesgcm = AESGCM(key)
    nonce = os.urandom(12)
    ciphertext = aesgcm.encrypt(nonce, plaintext, None)
    # GCM tag is the last 16 bytes
    actual_ciphertext = ciphertext[:-16]
    tag = ciphertext[-16:]
    return {
        "ciphertext": base64.b64encode(actual_ciphertext).decode('utf-8'),
        "nonce": base64.b64encode(nonce).decode('utf-8'),
        "tag": base64.b64encode(tag).decode('utf-8')
    }

def decrypt_payload(payload: dict, key: bytes) -> bytes:
    aesgcm = AESGCM(key)
    ciphertext = base64.b64decode(payload["ciphertext"])
    nonce = base64.b64decode(payload["nonce"])
    tag = base64.b64decode(payload["tag"])
    return aesgcm.decrypt(nonce, ciphertext + tag, None)


async def ask_operator(device_id: str, device_name: str) -> bool:
    """Ask at the terminal before trusting a new device."""
    answer = await asyncio.to_thread(
        input, f"[?] Pair with '{device_name}' ({device_id})? [y/N] ")
    return answer.strip().lower() in ("y", "yes")


def make_handler(approve=None):
    """Build a connection handler. `approve(device_id, name)` decides pairing;
    it may be sync or async. Default: ask the operator at the terminal."""
    approve = approve or ask_operator

    async def error(websocket, code):
        await websocket.send(json.dumps({"type": "error", "error": code}))

    async def handler(websocket):
        print(f"[+] Client connected from {websocket.remote_address}")
        session_key = None
        client_id = None
        try:
            async for message in websocket:
                try:
                    data = json.loads(message)
                except (ValueError, TypeError):
                    await error(websocket, "bad_json")
                    continue
                if not isinstance(data, dict):
                    await error(websocket, "bad_message")
                    continue
                msg_type = data.get("type")

                if msg_type == "pair_request":
                    device_id = data.get("deviceId")
                    name = str(data.get("deviceName") or "unknown device")
                    their_pem = data.get("publicKeyPem")
                    if not isinstance(device_id, str) or not isinstance(their_pem, str):
                        await error(websocket, "bad_pair_request")
                        continue
                    try:
                        key = derive_session_key(their_pem.encode('utf-8'))
                    except (ValueError, TypeError):
                        await error(websocket, "bad_pair_request")
                        continue
                    ok = approve(device_id, name)
                    if asyncio.iscoroutine(ok):
                        ok = await ok
                    if not ok:
                        print(f"[-] Pairing with {device_id} rejected")
                        await websocket.send(json.dumps({
                            "type": "pair_confirm", "deviceId": SERVER_ID,
                            "deviceName": SERVER_NAME, "accepted": False,
                            "timestamp": now_ms()}))
                        continue
                    session_key, client_id = key, device_id
                    TRUST_STORE[client_id] = their_pem
                    await websocket.send(json.dumps({
                        "type": "pair_confirm", "deviceId": SERVER_ID,
                        "deviceName": SERVER_NAME, "accepted": True,
                        "serverPublicKeyPem": server_public_pem,
                        "timestamp": now_ms()}))
                    print(f"[<] Paired with {client_id}")
                    CONNECTED_CLIENTS.add(websocket)

                elif msg_type == "encrypted_payload":
                    if not session_key:
                        await error(websocket, "not_paired")
                        continue
                    try:
                        plaintext = decrypt_payload(data["payload"], session_key)
                        inner_msg = json.loads(plaintext.decode('utf-8'))
                        inner_type = inner_msg["type"]
                    except Exception:
                        # covers bad base64, missing fields and a failed GCM tag
                        await error(websocket, "decrypt_failed")
                        continue
                    print(f"[*] Decrypted inner message from {client_id}: {inner_type}")
                    # Echo back for testing
                    response_inner = {
                        "type": "clipboard_update",
                        "content": f"Echo from server: received {inner_type}",
                        "timestamp": now_ms()}
                    await websocket.send(json.dumps({
                        "type": "encrypted_payload", "deviceId": SERVER_ID,
                        "payload": encrypt_payload(
                            json.dumps(response_inner).encode('utf-8'), session_key)}))

                elif msg_type == "heartbeat":
                    await websocket.send(json.dumps({
                        "type": "heartbeat_ack", "deviceId": SERVER_ID,
                        "timestamp": now_ms()}))

                else:
                    await error(websocket, "unknown_type")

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
