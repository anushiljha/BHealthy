"""Receive the app's automatic backups and keep every one.

Usage:
    python tools/receive_backups.py FOLDER --login YOU [--port 8765]

The app sends a copy of its log after a workout. This saves it in FOLDER, which
should be a private folder outside the repo that no cloud service syncs.

It listens on this computer only. Tailscale Serve passes requests on to it and
says who sent them, so only YOU, your Tailscale login, gets an answer:

    tailscale serve --bg --set-path /backups http://127.0.0.1:8765

There are three requests, and none of them deletes or replaces a file:

    PUT /backups/NAME   save a copy; the answer holds the saved file's SHA-256
    GET /backups/       list the copies
    GET /backups/NAME   read one

A copy is written under a temporary name and gets its real one only after it
turns out to be a whole BHealthy database.

See docs/specs/automatic-backups.md.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
import shutil
import socket
import sqlite3
import sys
import tempfile
import threading
from datetime import datetime
from http import HTTPStatus
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

PORT = 8765
MAX_BYTES = 50 * 1024 * 1024
KEEP_FREE_BYTES = 1024 * 1024 * 1024
APPLICATION_ID = 0x42484C59  # "BHLY", written into every database by the app
DRAFT_PREFIX = ".receiving-"
CHUNK = 64 * 1024

# BHealthy-auto-2027-01-05-181502-42-sessions.sqlite
_NAME = re.compile(r"BHealthy-auto-([0-9]{4}-[0-9]{2}-[0-9]{2}-[0-9]{6})-(0|[1-9][0-9]{0,5})-(sessions?)\.sqlite")


class Refused(Exception):
    """A request that gets an error for an answer."""

    def __init__(self, status: HTTPStatus, reason: str) -> None:
        super().__init__(reason)
        self.status = status


def is_copy_name(name: str) -> bool:
    """Whether `name` is exactly one the app writes. Anything else could reach outside the folder."""
    match = _NAME.fullmatch(name)
    if not match:
        return False
    moment, sessions, noun = match.groups()
    try:
        datetime.strptime(moment, "%Y-%m-%d-%H%M%S")
    except ValueError:
        return False
    return noun == ("session" if sessions == "1" else "sessions")


def is_whole_backup(path: Path) -> bool:
    """Whether the file is a BHealthy database that SQLite finds whole. Doesn't change it."""
    try:
        database = sqlite3.connect(f"{path.resolve().as_uri()}?mode=ro&immutable=1", uri=True)
    except sqlite3.Error:
        return False
    try:
        database.execute("PRAGMA trusted_schema = OFF")
        return (
            database.execute("PRAGMA application_id").fetchone() == (APPLICATION_ID,)
            and database.execute("PRAGMA quick_check").fetchall() == [("ok",)]
            and database.execute("PRAGMA foreign_key_check").fetchone() is None
        )
    except sqlite3.Error:
        return False
    finally:
        database.close()


def sha256(path: Path) -> str:
    with path.open("rb") as file:
        return hashlib.file_digest(file, "sha256").hexdigest()


class Body:
    """What a request carries. Counts what's left, so it never reads into the next request."""

    def __init__(self, file, length: int) -> None:
        self._file = file
        self.left = length

    def read(self, size: int) -> bytes:
        chunk = self._file.read(min(size, self.left))
        self.left -= len(chunk)
        return chunk


class Copies:
    """The folder, and the only ways to use it."""

    def __init__(self, folder: Path) -> None:
        self.folder = folder
        self._lock = threading.Lock()
        # Left by a computer that went off in the middle of one.
        for draft in folder.glob(f"{DRAFT_PREFIX}*"):
            draft.unlink(missing_ok=True)

    def list(self) -> list[dict[str, str | int]]:
        return [
            {"name": path.name, "bytes": path.stat().st_size}
            for path in sorted(self.folder.iterdir())
            if is_copy_name(path.name) and path.is_file()
        ]

    def path(self, name: str) -> Path:
        path = self.folder / name
        if not is_copy_name(name) or not path.is_file():
            raise Refused(HTTPStatus.NOT_FOUND, "there's no such copy")
        return path

    def save(self, name: str, body: Body) -> tuple[bool, str]:
        """Saves `body` as `name`. Returns whether the file is new, and its SHA-256."""
        if not is_copy_name(name):
            raise Refused(HTTPStatus.BAD_REQUEST, "that isn't a copy's name")
        if body.left > MAX_BYTES:
            raise Refused(HTTPStatus.REQUEST_ENTITY_TOO_LARGE, f"a copy can't be over {MAX_BYTES:,} bytes")
        if shutil.disk_usage(self.folder).free - body.left < KEEP_FREE_BYTES:
            raise Refused(HTTPStatus.INSUFFICIENT_STORAGE, "there's no room for the copy")

        handle, draft_name = tempfile.mkstemp(prefix=DRAFT_PREFIX, dir=self.folder)
        draft = Path(draft_name)
        try:
            with os.fdopen(handle, "wb") as file:
                while body.left:
                    chunk = body.read(CHUNK)
                    if not chunk:
                        raise Refused(HTTPStatus.BAD_REQUEST, "the copy was cut short")
                    file.write(chunk)
                file.flush()
                os.fsync(file.fileno())
            if not is_whole_backup(draft):
                raise Refused(HTTPStatus.UNPROCESSABLE_ENTITY, "that isn't a whole BHealthy backup")
            digest = sha256(draft)
            target = self.folder / name
            with self._lock:
                if target.exists():
                    if sha256(target) == digest:
                        return False, digest
                    raise Refused(HTTPStatus.CONFLICT, "another copy has that name")
                draft.rename(target)
            return True, digest
        finally:
            draft.unlink(missing_ok=True)


class Handler(BaseHTTPRequestHandler):
    server: Receiver
    protocol_version = "HTTP/1.1"
    server_version = "BHealthy"
    sys_version = ""
    # Seconds without a byte before a connection is given up.
    timeout = 30

    def do_GET(self) -> None:
        self._answer(self._get)

    def do_PUT(self) -> None:
        self._answer(self._put)

    def _answer(self, handle) -> None:
        length = self.headers.get("Content-Length", "")
        self.body = Body(self.rfile, int(length)) if re.fullmatch(r"[0-9]{1,18}", length) else None
        try:
            self._check_login()
            handle()
        except Refused as refusal:
            self.close_connection = True
            self._discard_body()
            self._send_json(refusal.status, {"error": str(refusal)})
            print(f"refused, {refusal.status.value}: {refusal}", flush=True)
        except OSError as error:
            self.close_connection = True
            print(f"failed: {error}", flush=True)
            try:
                self._discard_body()
                self._send_json(HTTPStatus.INTERNAL_SERVER_ERROR, {"error": "the computer couldn't save or read the copy"})
            except OSError:
                pass  # The phone is gone, and will try again.

    def _discard_body(self) -> None:
        """Reads what a refused request still sends. Closing on it would cut the line before the phone reads why."""
        if self.body and self.body.left <= MAX_BYTES:
            while self.body.read(CHUNK):
                pass

    def _check_login(self) -> None:
        # Serve removes any login the sender wrote and adds the real one.
        logins = self.headers.get_all("Tailscale-User-Login", [])
        if len(logins) != 1 or logins[0].strip().casefold() != self.server.login:
            raise Refused(HTTPStatus.FORBIDDEN, "this computer doesn't know you")

    def _name(self) -> str:
        """The part after /backups/. Serve takes that off, and a request straight to the port has it."""
        return self.path.removeprefix("/backups").removeprefix("/")

    def _get(self) -> None:
        name = self._name()
        if not name:
            self._send_json(HTTPStatus.OK, {"copies": self.server.copies.list()})
            return
        with self.server.copies.path(name).open("rb") as file:
            self.send_response(HTTPStatus.OK)
            self.send_header("Content-Type", "application/vnd.sqlite3")
            self.send_header("Content-Length", str(os.fstat(file.fileno()).st_size))
            self.end_headers()
            shutil.copyfileobj(file, self.wfile)

    def _put(self) -> None:
        if self.body is None:
            raise Refused(HTTPStatus.LENGTH_REQUIRED, "the copy's size is missing")
        name = self._name()
        is_new, digest = self.server.copies.save(name, self.body)
        self._send_json(HTTPStatus.CREATED if is_new else HTTPStatus.OK, {"name": name, "sha256": digest})
        print(f"{'saved' if is_new else 'already here'}: {name}", flush=True)

    def _send_json(self, status: HTTPStatus, value: dict) -> None:
        data = json.dumps(value).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        if self.close_connection:
            self.send_header("Connection", "close")
        self.end_headers()
        self.wfile.write(data)

    def log_message(self, format: str, *args) -> None:
        """Nothing: the lines above say what matters, and a hidden window has no stderr."""


class Receiver(ThreadingHTTPServer):
    daemon_threads = True
    # On Windows, reusing an address would let a second program share the port.
    allow_reuse_address = os.name != "nt"

    def __init__(self, folder: Path, login: str, port: int = PORT) -> None:
        self.copies = Copies(folder)
        self.login = login.strip().casefold()
        super().__init__(("127.0.0.1", port), Handler)

    def server_bind(self) -> None:
        if os.name == "nt":
            self.socket.setsockopt(socket.SOL_SOCKET, socket.SO_EXCLUSIVEADDRUSE, 1)
        super().server_bind()

    def handle_error(self, request, client_address) -> None:
        """Serve drops connections it no longer needs, which isn't worth a page of errors."""
        if not isinstance(sys.exc_info()[1], ConnectionError):
            super().handle_error(request, client_address)


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description="Receive the app's automatic backups and keep every one.")
    parser.add_argument("folder", type=Path)
    parser.add_argument("--login", required=True, help="your Tailscale login; nobody else gets an answer")
    parser.add_argument("--port", type=int, default=PORT)
    args = parser.parse_args(argv)
    if not args.login.strip():
        parser.error("--login can't be empty")
    if not args.folder.is_dir():
        print(f"{args.folder}: there's no such folder; make a private one for the copies")
        return 2
    try:
        receiver = Receiver(args.folder, args.login, args.port)
    except OSError as error:
        print(f"port {args.port}: can't listen, is it already running? {error}")
        return 2
    with receiver:
        print(f"waiting for copies on 127.0.0.1:{receiver.server_address[1]}", flush=True)
        try:
            receiver.serve_forever()
        except KeyboardInterrupt:
            pass
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
