"""Regenerate protocol/fixtures/crypto_vectors.json (test-only keys, fixed nonce).

Run from the repo root: python protocol/make_fixtures.py
Both desktop/tests and test/protocol_fixtures_test.dart check these vectors.
"""
import base64
import hashlib
import json
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "desktop"))
from cryptography.hazmat.primitives.asymmetric import ec  # noqa: E402
import server  # noqa: E402


def test_key(label):
    # deterministic, publicly known: NEVER use these keys for anything real
    d = int.from_bytes(hashlib.sha256(label.encode()).digest(), "big") % (2**256 - 2**224) + 1
    return ec.derive_private_key(d, ec.SECP256R1()), d


client, client_d = test_key("syncbridge-test-vector-client")
desk, desk_d = test_key("syncbridge-test-vector-desktop")
key = server.derive_session_key(server.public_key_to_pem(desk.public_key()), private_key=client)
assert key == server.derive_session_key(server.public_key_to_pem(client.public_key()), private_key=desk)
plaintext = json.dumps({"type": "clipboardSync", "deviceId": "phone-test", "timestamp": 1765670400000,
                        "content": "héllo ✓", "format": "text/plain", "sourceTag": "test",
                        "direction": "android_to_desktop"}, separators=(",", ":"), ensure_ascii=False)
nonce = bytes(range(12))
vectors = {
    "_comment": "Public test vectors only. The private scalars are derived from fixed labels and are not secret.",
    "clientPrivateScalarHex": format(client_d, "064x"),
    "clientPublicKeyPem": server.public_key_to_pem(client.public_key()),
    "desktopPrivateScalarHex": format(desk_d, "064x"),
    "desktopPublicKeyPem": server.public_key_to_pem(desk.public_key()),
    "sessionKeyHex": key.hex(),
    "plaintext": plaintext,
    "encryptedPayload": server.encrypt_payload(plaintext.encode("utf-8"), key, nonce=nonce),
}
out = ROOT / "protocol/fixtures/crypto_vectors.json"
out.write_text(json.dumps(vectors, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
print("wrote", out)
