#!/usr/bin/env python3
"""Lets people in through a website: tools/web_door.py [PORT] [GAME PORT]

For a server whose router lets nothing in. It listens on this computer only, for a tunnel or
proxy that does the HTTPS (docs/SERVERS.md). A web socket carries the game's own packets, one
in each message, and they're passed on to the server as if they came from this computer.
Anybody who asks without a web socket gets what the server says about itself.
"""
import asyncio
import base64
import hashlib
import json
import struct
import sys
import time

MOST = 64                # people at once
MOST_EACH = 8            # from one address
BIGGEST = 4096           # bytes in a message, the game never needs more than about 1400
QUIET = 60               # seconds without a word and you're out
FULL = 400_000           # bytes waiting to go out. After that it's lost, like on a bad line
PER_SECOND = 600_000     # bytes we take from one person
GAME = ("127.0.0.1", int(sys.argv[2]) if len(sys.argv) > 2 else 9894)

here = {}                # address -> how many


class Game(asyncio.DatagramProtocol):
    """The side that talks to the server."""

    def __init__(self, writer):
        self.writer = writer

    def datagram_received(self, data, _from):
        if self.writer.is_closing() or self.writer.transport.get_write_buffer_size() > FULL:
            return
        size = len(data)
        self.writer.write((struct.pack("!BB", 0x82, size) if size < 126 else struct.pack("!BBH", 0x82, 126, size)) + data)

    def error_received(self, _why):
        pass             # the server is closed for a moment


async def ask_server():
    reader, writer = await asyncio.wait_for(asyncio.open_connection(*GAME), 2)
    writer.write(b"fishing?")
    try:
        return json.loads(await asyncio.wait_for(reader.readline(), 3))
    finally:
        writer.close()


async def read_message(reader):
    """(kind, what was said), or None when it's over or makes no sense."""
    first, second = await reader.readexactly(2)
    size = second & 127
    if size == 126:
        size = struct.unpack("!H", await reader.readexactly(2))[0]
    if not first & 0x80 or not second & 0x80 or size > BIGGEST:
        return None
    mask = await reader.readexactly(4)
    data = await reader.readexactly(size)
    long = (mask * (size // 4 + 1))[:size]
    return first & 15, (int.from_bytes(data, "big") ^ int.from_bytes(long, "big")).to_bytes(size, "big")


async def carry(reader, writer):
    game, _ = await asyncio.get_running_loop().create_datagram_endpoint(lambda: Game(writer), remote_addr=GAME)
    taken, since = 0, time.monotonic()
    try:
        while True:
            got = await asyncio.wait_for(read_message(reader), QUIET)
            if got is None or got[0] == 8:
                return
            kind, data = got
            if kind == 9:
                writer.write(struct.pack("!BB", 0x8A, len(data)) + data)
            elif kind == 2:
                now = time.monotonic()
                if now - since > 1:
                    taken, since = 0, now
                taken += len(data)
                if taken < PER_SECOND:
                    game.sendto(data)
    finally:
        game.close()


async def answer(writer, status, body=b"", kind="application/json"):
    writer.write(f"HTTP/1.1 {status}\r\nContent-Type: {kind}\r\nContent-Length: {len(body)}\r\nCache-Control: no-store\r\nConnection: close\r\n\r\n".encode() + body)
    await writer.drain()


async def visit(reader, writer):
    who = None
    try:
        head = (await asyncio.wait_for(reader.readuntil(b"\r\n\r\n"), 10)).decode("latin-1").split("\r\n")
        said = {k.strip().lower(): v.strip() for k, _, v in (line.partition(":") for line in head[1:]) if k}
        if not head[0].startswith("GET "):
            return await answer(writer, "405 Method Not Allowed")
        if said.get("upgrade", "").lower() != "websocket":
            try:
                return await answer(writer, "200 OK", json.dumps(await ask_server()).encode())
            except (OSError, ValueError, asyncio.TimeoutError):
                return await answer(writer, "503 Service Unavailable", b'{"error": "closed"}')
        address = said.get("cf-connecting-ip", "?")
        if sum(here.values()) >= MOST or here.get(address, 0) >= MOST_EACH or not said.get("sec-websocket-key"):
            return await answer(writer, "503 Service Unavailable", b'{"error": "full"}')
        who = address
        here[who] = here.get(who, 0) + 1
        key = base64.b64encode(hashlib.sha1((said["sec-websocket-key"] + "258EAFA5-E914-47DA-95CA-C5AB0DC85B11").encode()).digest()).decode()
        writer.write(f"HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Accept: {key}\r\n\r\n".encode())
        await carry(reader, writer)
    except (OSError, EOFError, asyncio.TimeoutError, asyncio.LimitOverrunError):
        pass
    finally:
        if who is not None:
            here[who] -= 1
            if here[who] <= 0:
                del here[who]
        writer.close()


async def main():
    port = int(sys.argv[1]) if len(sys.argv) > 1 else 3142
    server = await asyncio.start_server(visit, "127.0.0.1", port, limit=16384)
    print(f"The web door is open on 127.0.0.1:{port}, to the server on {GAME[1]}", flush=True)
    async with server:
        await server.serve_forever()


if __name__ == "__main__":
    try:
        asyncio.run(main())
    except KeyboardInterrupt:
        pass
