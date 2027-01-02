#!/usr/bin/env python3
"""A-Loan co-op relay.

Rooms with a 4-letter code. The server only forwards messages: the first player
of each room (the host) runs the game. It can also serve the web build, so one
ngrok tunnel is enough for browser, Android and PC players.

    pip install -r requirements.txt
    python relay.py                       # relay only, port 8765
    python relay.py --web ../build/web    # relay + browser version
"""
import argparse
import gzip
import json
import random
import time
from pathlib import Path

try:
    import brotli  # optional: about 20% smaller downloads than gzip
except ImportError:
    brotli = None

from aiohttp import WSMsgType, web

PROTO = 2
MAX_PLAYERS = 4
MAX_ROOMS = 200
MAX_MSG = 16 * 1024
MAX_PER_SECOND = 120
ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"

rooms: dict[str, "Room"] = {}
sent_bytes = 0


class Room:
    def __init__(self, code: str):
        self.code = code
        self.players: dict[int, tuple[web.WebSocketResponse, str]] = {}
        self.info: dict[int, dict] = {}  # id -> chosen character and ready flag
        self.next_id = 1
        self.host = 1
        self.started = False

    def add(self, ws, name: str, char: int) -> int:
        pid = self.next_id
        self.next_id += 1
        taken = {n for _, n in self.players.values()}
        base, number = name, 2
        while name in taken:
            name, number = f"{base[:12]} {number}", number + 1
        self.info[pid] = {"char": char, "ready": False}
        self.players[pid] = (ws, name)
        return pid

    def roster(self) -> list:
        return [{"id": pid, "name": name, **self.info[pid]} for pid, (_, name) in self.players.items()]

    async def send(self, pid: int, data: dict):
        entry = self.players.get(pid)
        if entry and not entry[0].closed:
            try:
                global sent_bytes
                text = json.dumps(data, separators=(",", ":"))
                sent_bytes += len(text)
                await entry[0].send_str(text)
            except (ConnectionError, RuntimeError):
                pass

    async def broadcast(self, data: dict, skip: int = 0):
        for pid in list(self.players):
            if pid != skip:
                await self.send(pid, data)


def new_code() -> str:
    while True:
        code = "".join(random.choices(ALPHABET, k=4))
        if code not in rooms:
            return code


def clean_name(raw) -> str:
    name = "".join(c for c in str(raw or "") if c.isprintable()).strip()
    return name[:14] or "amigo"


def clean_char(raw) -> int:
    return raw if isinstance(raw, int) and 0 <= raw < 64 else 0


async def websocket_handler(request: web.Request):
    ws = web.WebSocketResponse(max_msg_size=MAX_MSG, heartbeat=20)
    await ws.prepare(request)
    room: Room | None = None
    pid = 0
    window, count = 0, 0

    async def fail(reason: str):
        await ws.send_json({"t": "error", "reason": reason})

    try:
        async for msg in ws:
            if msg.type != WSMsgType.TEXT:
                continue
            now = int(time.monotonic())
            if now != window:
                window, count = now, 0
            count += 1
            if count > MAX_PER_SECOND:
                continue
            try:
                data = json.loads(msg.data)
                kind = data["t"]
            except (ValueError, KeyError, TypeError):
                continue

            if kind in ("create", "join") and room is None:
                if data.get("v") != PROTO:
                    await fail("Versión distinta: actualiza el juego")
                    continue
                if kind == "create":
                    if len(rooms) >= MAX_ROOMS:
                        await fail("Servidor lleno")
                        continue
                    target = Room(new_code())
                    rooms[target.code] = target
                else:
                    target = rooms.get(str(data.get("code", "")).upper().strip())
                    if target is None:
                        await fail("Esa sala no existe")
                        continue
                    if target.started:
                        await fail("La partida ya ha empezado")
                        continue
                    if len(target.players) >= MAX_PLAYERS:
                        await fail("La sala está llena (4)")
                        continue
                room = target
                pid = room.add(ws, clean_name(data.get("name")), clean_char(data.get("char")))
                await room.send(pid, {"t": "joined", "code": room.code, "id": pid,
                                      "host": room.host, "players": room.roster()})
                await room.broadcast({"t": "players", "players": room.roster()}, skip=pid)
            elif room is None:
                continue
            elif kind == "msg":
                out = {"t": "msg", "from": pid, "d": data.get("d")}
                to = data.get("to", 0)
                if to:
                    await room.send(to, out)
                else:
                    await room.broadcast(out, skip=pid)
            elif kind == "lock" and pid == room.host:
                room.started = bool(data.get("on", True))
                if not room.started:
                    for info in room.info.values():
                        info["ready"] = False
                    await room.broadcast({"t": "players", "players": room.roster()})
            elif kind == "set" and not room.started:
                if "char" in data:
                    room.info[pid]["char"] = clean_char(data["char"])
                if "ready" in data:
                    room.info[pid]["ready"] = bool(data["ready"])
                await room.broadcast({"t": "players", "players": room.roster()})
    finally:
        if room is not None and pid in room.players:
            del room.players[pid]
            if pid == room.host:
                await room.broadcast({"t": "closed", "reason": "El anfitrión ha salido"})
                for other, _ in list(room.players.values()):
                    await other.close(message="El anfitrión ha salido".encode())
                room.players.clear()
            else:
                await room.broadcast({"t": "players", "players": room.roster(), "left": pid})
            if not room.players:
                rooms.pop(room.code, None)
    return ws


def precompress(root: Path):
    """aiohttp sends file.br / file.gz instead of file to browsers that accept them."""
    packers = [(".gz", lambda raw: gzip.compress(raw, 6))]
    if brotli:
        packers.append((".br", lambda raw: brotli.compress(raw, quality=9)))
    for path in root.iterdir():
        if path.suffix not in (".wasm", ".pck", ".js"):
            continue
        for suffix, pack in packers:
            packed = path.with_name(path.name + suffix)
            if not packed.exists() or packed.stat().st_mtime < path.stat().st_mtime:
                print("compressing", packed.name)
                packed.write_bytes(pack(path.read_bytes()))


async def revalidate(_request, response):
    """Browsers keep the files and only ask "has it changed?": repeat visits are instant."""
    if isinstance(response, web.FileResponse):
        response.headers["Cache-Control"] = "no-cache"


def build_app(web_dir: str | None) -> web.Application:
    app = web.Application()
    app.router.add_get("/ws", websocket_handler)
    app.router.add_get("/health", lambda _r: web.json_response(
        {"ok": True, "rooms": len(rooms), "sent_mb": round(sent_bytes / 1e6, 2)}))
    if web_dir:
        root = Path(web_dir).resolve()
        precompress(root)

        async def index(_request):
            return web.FileResponse(root / "index.html")

        app.on_response_prepare.append(revalidate)
        app.router.add_get("/", index)
        app.router.add_static("/", root)
    return app


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--host", default="0.0.0.0")
    parser.add_argument("--port", type=int, default=8765)
    parser.add_argument("--web", help="folder with the exported web build")
    args = parser.parse_args()
    web.run_app(build_app(args.web), host=args.host, port=args.port)
