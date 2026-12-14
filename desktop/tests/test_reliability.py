"""Reliability tests for desktop/server.py (AUTOPILOT task 4): reconnect after a
drop, heartbeat timeout, large chunked files, interrupted and resumed transfers,
and clipboard conflicts. All over a real local WebSocket."""
import asyncio
import base64
import hashlib
import json
import os

import websockets

from test_server import Client, run, open_
import server

CHUNK = 256 * 1024


class Phone:
    """A paired app connection."""

    def __init__(self, ws, key, device_id):
        self.ws, self.key, self.device_id = ws, key, device_id

    async def send(self, inner):
        await self.ws.send(json.dumps({"type": "encrypted", "deviceId": self.device_id,
                                       "payload": server.encrypt_payload(json.dumps(inner).encode(), self.key)}))

    async def ask(self, inner):
        await self.send(inner)
        return open_(await self.ws.recv(), self.key)


async def pair(port, client, device_id="phone-1"):
    ws = await websockets.connect(f"ws://127.0.0.1:{port}")
    await ws.send(json.dumps({"type": "pairRequest", "deviceId": device_id, "timestamp": 1,
                              "deviceName": device_id, "publicKeyPem": client.pem, "nonce": "n"}))
    confirm = json.loads(await ws.recv())
    assert confirm["accepted"] is True, confirm
    return Phone(ws, client.session_key(confirm["serverPublicKeyPem"]), device_id)


async def serve(tmp_path, fn, **kw):
    server.TRUST_STORE.clear()
    kw.setdefault("approve", lambda *_: True)
    kw.setdefault("clipboard", server.Clipboard())
    kw.setdefault("receive_dir", str(tmp_path))
    async with websockets.serve(server.make_handler(**kw), "127.0.0.1", 0) as srv:
        return await fn(srv.sockets[0].getsockname()[1])


def file_messages(data, file_id="f1", name="report.pdf"):
    chunks = [data[i:i + CHUNK] for i in range(0, len(data), CHUNK)]
    digest = hashlib.sha256(data).hexdigest()
    start = {"type": "fileTransferStart", "deviceId": "phone-1", "timestamp": 1, "fileId": file_id,
             "filename": name, "size": len(data), "chunkCount": len(chunks), "checksum": digest}
    body = [{"type": "fileChunk", "deviceId": "phone-1", "timestamp": 1, "fileId": file_id,
             "chunkIndex": i, "data": base64.b64encode(c).decode(),
             "chunkChecksum": hashlib.sha256(c).hexdigest()} for i, c in enumerate(chunks)]
    done = {"type": "fileTransferComplete", "deviceId": "phone-1", "timestamp": 1,
            "fileId": file_id, "finalChecksum": digest}
    return start, body, done


# -- reconnect ---------------------------------------------------------------

def test_reconnect_with_same_key_is_not_asked_again_but_a_new_key_is(tmp_path):
    asked = []
    c = Client()

    async def flow(port):
        p = await pair(port, c)
        await p.ws.close()                                   # connection drops
        p = await pair(port, c)                              # app reconnects with its key
        hb = await p.ask({"type": "heartbeat", "deviceId": "phone-1", "timestamp": 2, "latencyMs": 0})
        await p.ws.close()
        await pair(port, Client())                           # same id, different key
        return hb

    hb = run(serve(tmp_path, flow, approve=lambda dev, name: asked.append(dev) or True))
    assert hb["type"] == "heartbeat"
    assert asked == ["phone-1", "phone-1"]                   # first pairing and the new key only


# -- heartbeat timeout -------------------------------------------------------

def test_silent_connection_is_closed_after_idle_timeout(tmp_path):
    async def flow(port):
        p = await pair(port, Client())
        await asyncio.sleep(0.6)
        try:
            await asyncio.wait_for(p.ws.recv(), 1)
        except websockets.exceptions.ConnectionClosed as e:
            return e.rcvd.code if e.rcvd else None
        return "still open"

    assert run(serve(tmp_path, flow, idle_timeout=0.3)) == 1001


def test_heartbeats_keep_the_connection_open(tmp_path):
    async def flow(port):
        p = await pair(port, Client())
        for _ in range(6):                                   # 0.6 s total, timeout 0.3 s
            await asyncio.sleep(0.1)
            assert (await p.ask({"type": "heartbeat", "deviceId": "phone-1", "timestamp": 2,
                                 "latencyMs": 0}))["type"] == "heartbeat"
        return p.ws.state.name

    assert run(serve(tmp_path, flow, idle_timeout=0.3)) == "OPEN"


# -- large files -------------------------------------------------------------

def test_large_file_arrives_intact_in_chunks(tmp_path):
    data = os.urandom(5 * 1024 * 1024 + 123)                 # 21 chunks, last one short
    start, chunks, done = file_messages(data)

    async def flow(port):
        p = await pair(port, Client())
        acks = [(await p.ask(start))["lastReceivedChunk"]]
        for m in chunks:
            acks.append((await p.ask(m))["lastReceivedChunk"])
        return acks, await p.ask(done)

    acks, fin = run(serve(tmp_path, flow))
    assert acks == list(range(-1, len(chunks)))
    assert fin["type"] == "fileTransferComplete"
    assert (tmp_path / "report.pdf").read_bytes() == data
    assert not os.listdir(tmp_path / ".partial")


def test_interrupted_transfer_resumes_after_last_good_chunk(tmp_path):
    data = os.urandom(10 * CHUNK)
    start, chunks, done = file_messages(data)
    c = Client()

    async def flow(port):
        p = await pair(port, c)
        await p.ask(start)
        for m in chunks[:4]:
            await p.ask(m)
        await p.send(chunks[4])                              # sent, then the link drops
        await p.ws.close()
        await asyncio.sleep(0.05)
        p = await pair(port, c)
        resume_at = (await p.ask(start))["lastReceivedChunk"]
        for m in chunks[resume_at + 1:]:
            await p.ask(m)
        return resume_at, await p.ask(done)

    resume_at, fin = run(serve(tmp_path, flow))
    assert resume_at in (3, 4)                               # chunk 4 may or may not have landed
    assert fin["type"] == "fileTransferComplete"
    assert (tmp_path / "report.pdf").read_bytes() == data


def test_duplicate_gap_and_corrupt_chunks(tmp_path):
    data = os.urandom(3 * CHUNK)
    start, chunks, done = file_messages(data)
    bad = dict(chunks[1], data=base64.b64encode(b"x" * CHUNK).decode())

    async def flow(port):
        p = await pair(port, Client())
        await p.ask(start)
        r = [(await p.ask(chunks[0]))["lastReceivedChunk"],
             (await p.ask(chunks[0]))["lastReceivedChunk"],     # duplicate: ignored
             (await p.ask(chunks[2]))["lastReceivedChunk"],     # gap: tells sender where it is
             (await p.ask(bad))["error"]]                        # checksum mismatch: refused
        for m in chunks[1:]:
            r.append((await p.ask(m))["lastReceivedChunk"])
        r.append((await p.ask(done))["type"])
        return r

    assert run(serve(tmp_path, flow)) == [0, 0, 0, "chunk_checksum", 1, 2, "fileTransferComplete"]
    assert (tmp_path / "report.pdf").read_bytes() == data


def test_wrong_final_checksum_keeps_nothing_and_names_are_sanitised(tmp_path):
    data = os.urandom(CHUNK + 1)
    start, chunks, done = file_messages(data, name="../../etc/passwd")
    lie = dict(done, finalChecksum="0" * 64)

    async def flow(port):
        p = await pair(port, Client())
        await p.ask(start)
        for m in chunks:
            await p.ask(m)
        bad = await p.ask(lie)
        await p.ask(start)
        for m in chunks:
            await p.ask(m)
        return bad, await p.ask(done)

    bad, good = run(serve(tmp_path, flow))
    assert bad["error"] == "file_checksum"
    assert good["type"] == "fileTransferComplete"
    assert sorted(os.listdir(tmp_path)) == [".partial", "passwd"]
    assert (tmp_path / "passwd").read_bytes() == data


def test_oversized_or_inconsistent_start_is_refused(tmp_path):
    async def flow(port):
        p = await pair(port, Client())
        base = {"type": "fileTransferStart", "deviceId": "phone-1", "timestamp": 1, "fileId": "f",
                "filename": "a", "checksum": "0" * 64}
        return [(await p.ask(dict(base, size=server.MAX_FILE_BYTES + 1, chunkCount=3000)))["error"],
                (await p.ask(dict(base, size=10 * 1024 * 1024, chunkCount=2)))["error"]]

    assert run(serve(tmp_path, flow)) == ["bad_file_start", "bad_file_start"]


# -- clipboard conflicts -----------------------------------------------------

def clip(content, ts):
    return {"type": "clipboardSync", "deviceId": "x", "timestamp": ts, "content": content,
            "format": "text/plain", "sourceTag": "t", "direction": "android_to_desktop"}


def test_clipboard_conflict_newest_write_wins_on_both_sides(tmp_path):
    async def flow(port):
        a = await pair(port, Client(), "phone-a")
        b = await pair(port, Client(), "phone-b")
        r1, r2 = await asyncio.gather(a.ask(clip("from A", 200)), b.ask(clip("from B", 100)))
        return r1["content"], r2["content"], (await b.ask(clip("late B", 150)))["content"]

    # whichever arrives first, both end on A's newer value; an older write never overwrites it
    assert run(serve(tmp_path, flow)) == ("from A", "from A", "from A")


def test_clipboard_tie_is_broken_by_device_id_deterministically():
    for order in (("phone-a", "phone-b"), ("phone-b", "phone-a")):
        board = server.Clipboard()
        for dev in order:
            board.offer(f"from {dev}", "text/plain", 500, dev)
        assert board.content == "from phone-b"
