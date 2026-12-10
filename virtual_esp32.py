#!/usr/bin/env python3
"""Virtual SmartCast ESP32 control hub for trusted local development LANs.

Install: python -m pip install fastapi 'uvicorn[standard]' websockets zeroconf
Run:     python virtual_esp32.py --floor Floor-1 --port 80
Type h for help. Ctrl-C exits. This simulator has no authentication: keep it on a trusted LAN.
"""
from __future__ import annotations
import argparse
import asyncio
import contextlib
import json
import socket
import sys
import time
from typing import Any

from fastapi import FastAPI, WebSocket, WebSocketDisconnect
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel, Field
from zeroconf import IPVersion, ServiceInfo, Zeroconf
import uvicorn

VALID_EVENTS = {"PLAY", "PAUSE", "SEEK", "LOAD_MEDIA", "OFFER", "ANSWER", "ICE_CANDIDATE",
                "VOLUME_UP", "VOLUME_DOWN", "TV_POWER", "HOST_CHANGED", "PLAY_PAUSE",
                "HUB_STATUS", "BUTTON", "ROOM_CHANGED", "JOIN", "LEAVE"}


def lan_ip() -> str:
    sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    try:
        sock.connect(("192.0.2.1", 80))
        return sock.getsockname()[0]
    except OSError:
        return "127.0.0.1"
    finally:
        sock.close()


class WifiConfig(BaseModel):
    ssid: str = Field(default="", max_length=32)
    password: str = Field(default="", max_length=63)
    mode: str | None = None  # 'STA' or 'AP'; mode takes precedence for explicit simulation.
    floor: str | None = Field(default=None, max_length=32)


class Hub:
    def __init__(self, floor: str, port: int):
        self.started = time.monotonic()
        self.floor = floor
        self.mode = "STA"
        self.ssid = "Virtual-WiFi"
        self.ip = lan_ip()
        self.port = port
        self.clients: set[WebSocket] = set()
        self.lock = asyncio.Lock()
        self.app = FastAPI(title="Virtual SmartCast Hub", version="1.0.0")
        self.app.add_middleware(CORSMiddleware, allow_origins=["*"], allow_methods=["*"], allow_headers=["*"])
        self._routes()

    def status(self) -> dict[str, Any]:
        return {"mode": self.mode, "ip": self.ip if self.mode == "STA" else "192.168.4.1",
                "floor": self.floor, "connectedFloor": self.floor, "uptime": int(time.monotonic() - self.started),
                "staConnected": self.mode == "STA", "session": "virtual-session", "clients": len(self.clients),
                "ssid": self.ssid if self.mode == "STA" else "SmartCast-Hub"}

    async def broadcast(self, event: dict[str, Any], exclude: WebSocket | None = None) -> None:
        payload = json.dumps(event, separators=(",", ":"))
        async with self.lock:
            peers = tuple(self.clients)
        stale: list[WebSocket] = []
        for peer in peers:
            if peer is exclude:
                continue
            try:
                await peer.send_text(payload)
            except Exception:
                stale.append(peer)
        if stale:
            async with self.lock:
                self.clients.difference_update(stale)

    def _routes(self) -> None:
        @self.app.get("/api/status")
        async def get_status() -> dict[str, Any]:
            return self.status()

        @self.app.post("/api/wifi/configure")
        async def configure_wifi(config: WifiConfig) -> dict[str, Any]:
            if config.floor:
                self.floor = config.floor
            if config.mode and config.mode.upper() not in {"STA", "AP"}:
                return {"ok": False, "error": "mode must be STA or AP"}
            if config.mode:
                self.mode = config.mode.upper()
            elif config.ssid.strip():
                self.mode, self.ssid, self.ip = "STA", config.ssid.strip(), lan_ip()
            else:
                self.mode = "AP"
            await self.broadcast({"type": "HUB_STATUS", **self.status()})
            return {"ok": True, "rebooting": False, **self.status()}

        @self.app.post("/api/command")
        async def command(payload: dict[str, Any]) -> dict[str, Any]:
            event_type = str(payload.get("type") or payload.get("command") or "").upper()
            if event_type not in VALID_EVENTS:
                return {"ok": False, "error": "unsupported command"}
            payload["type"] = event_type
            payload.setdefault("floor", self.floor)
            await self.broadcast(payload)
            return {"ok": True}

        @self.app.websocket("/ws")
        async def websocket_endpoint(ws: WebSocket) -> None:
            await ws.accept()
            async with self.lock:
                self.clients.add(ws)
            await ws.send_json({"type": "HUB_STATUS", **self.status()})
            await self.broadcast({"type": "CLIENT_COUNT", "count": len(self.clients)})
            try:
                while True:
                    message = await ws.receive_json()
                    if not isinstance(message, dict):
                        continue
                    event_type = str(message.get("type") or message.get("command") or "").upper()
                    if event_type not in VALID_EVENTS:
                        await ws.send_json({"type": "ERROR", "message": "unsupported event"})
                        continue
                    message["type"] = event_type
                    message.setdefault("floor", self.floor)
                    # Forward the complete JSON event unchanged except normalized type/default floor.
                    await self.broadcast(message, exclude=ws)
            except WebSocketDisconnect:
                pass
            finally:
                async with self.lock:
                    self.clients.discard(ws)
                await self.broadcast({"type": "CLIENT_COUNT", "count": len(self.clients)})


async def terminal(hub: Hub) -> None:
    print("\nVirtual ESP32 controls: p=play/pause, +=volume up, -=volume down, t=TV power, 1/2=room beacon, a=AP, s=STA, h=help, q=quit")
    while True:
        try:
            line = await asyncio.to_thread(sys.stdin.readline)
        except (EOFError, asyncio.CancelledError):
            return
        if not line:
            await asyncio.sleep(0.1)
            continue
        key = line.strip().lower()
        if key in {"q", "quit"}:
            return
        if key in {"h", "help"}:
            print("p: PLAY_PAUSE | +: VOLUME_UP | -: VOLUME_DOWN | t: TV_POWER | 1/2: simulate BLE floor beacon | a: AP mode | s: STA mode | q: quit")
        elif key in {"1", "2"}:
            hub.floor = f"Floor-{key}"
            await hub.broadcast({"type": "ROOM_CHANGED", "floor": hub.floor, "source": "virtual-ble-beacon"})
            print(f"Simulated beacon: {hub.floor}")
        elif key in {"a", "s"}:
            hub.mode = "AP" if key == "a" else "STA"
            await hub.broadcast({"type": "HUB_STATUS", **hub.status()})
            print(f"Virtual network mode: {hub.mode} ({hub.status()['ip']})")
        elif key in {"p", "+", "-", "t"}:
            event_type = {"p": "PLAY_PAUSE", "+": "VOLUME_UP", "-": "VOLUME_DOWN", "t": "TV_POWER"}[key]
            await hub.broadcast({"type": "BUTTON", "command": event_type, "floor": hub.floor, "source": "virtual-button"})
            print(f"Sent {event_type}")
        else:
            print("Unknown command. Type h for help.")


def advertise(name: str, host: str, port: int) -> tuple[Zeroconf, list[ServiceInfo]]:
    zc = Zeroconf(ip_version=IPVersion.V4Only)
    infos = [ServiceInfo("_http._tcp.local.", f"{name}._http._tcp.local.", addresses=[socket.inet_aton(host)],
                         port=port, properties={"path": "/", "role": "smartcast-hub"}, server="smartcast.local."),
             ServiceInfo("_smartcast._tcp.local.", f"{name}._smartcast._tcp.local.", addresses=[socket.inet_aton(host)],
                         port=port, properties={"path": "/", "role": "smartcast-hub"}, server="smartcast.local.")]
    for info in infos:
        zc.register_service(info)
    return zc, infos


def main() -> None:
    parser = argparse.ArgumentParser(description="Virtual ESP32 SmartCast Hub")
    parser.add_argument("--host", default="0.0.0.0", help="bind interface (default all local interfaces)")
    parser.add_argument("--port", type=int, default=8080, help="HTTP/WebSocket port (use 80 if available)")
    parser.add_argument("--floor", default="Floor-1")
    parser.add_argument("--no-mdns", action="store_true", help="disable zeroconf advertisement")
    args = parser.parse_args()
    hub = Hub(args.floor, args.port)
    zc = infos = None
    if not args.no_mdns:
        try:
            zc, infos = advertise("SmartCast Hub", hub.ip, args.port)
            print(f"mDNS: smartcast.local (service _http._tcp.local) -> {hub.ip}:{args.port}")
        except Exception as exc:
            print(f"WARNING: mDNS advertisement failed: {exc}. Use manual IP.")
    config = uvicorn.Config(hub.app, host=args.host, port=args.port, log_level="info")
    server = uvicorn.Server(config)
    async def run() -> None:
        terminal_task = asyncio.create_task(terminal(hub))
        server_task = asyncio.create_task(server.serve())
        try:
            done, _ = await asyncio.wait({terminal_task, server_task}, return_when=asyncio.FIRST_COMPLETED)
            if terminal_task in done:
                server.should_exit = True
            await server_task
        finally:
            terminal_task.cancel()
            with contextlib.suppress(asyncio.CancelledError):
                await terminal_task
    try:
        print(f"Virtual ESP32 listening on {args.host}:{args.port}; app URL http://{hub.ip}:{args.port}")
        asyncio.run(run())
    except KeyboardInterrupt:
        pass
    finally:
        if zc and infos:
            for info in infos:
                zc.unregister_service(info)
            zc.close()

if __name__ == "__main__":
    main()
