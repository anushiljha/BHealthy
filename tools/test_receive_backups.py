"""Tests for receive_backups.py: a whole copy is kept, and nothing else gets in or goes away.

Run from the repo root:
    python -m pytest tools
"""

from __future__ import annotations

import hashlib
import http.client
import json
import re
import socket
import sqlite3
import subprocess
import sys
import threading
from collections.abc import Iterator
from pathlib import Path

import pytest

import receive_backups

YOU = "you@example.com"
NAME = "BHealthy-auto-2027-01-05-181502-42-sessions.sqlite"
LATER = "BHealthy-auto-2027-01-07-180010-43-sessions.sqlite"


def backup(path: Path, note: str = "a set", application_id: int = receive_backups.APPLICATION_ID, broken_key: bool = False) -> bytes:
    database = sqlite3.connect(path)
    database.executescript(
        f"""
        PRAGMA application_id = {application_id};
        CREATE TABLE session (id INTEGER PRIMARY KEY);
        CREATE TABLE logged_set (session_id INTEGER REFERENCES session (id), note TEXT);
        INSERT INTO session VALUES (1);
        """
    )
    database.executemany("INSERT INTO logged_set VALUES (?, ?)", [(2 if broken_key else 1, f"{note} {n}") for n in range(2000)])
    database.commit()
    database.close()
    return path.read_bytes()


@pytest.fixture
def copy(tmp_path: Path) -> bytes:
    return backup(tmp_path / "made.sqlite")


@pytest.fixture
def folder(tmp_path: Path) -> Path:
    path = tmp_path / "backups"
    path.mkdir()
    return path


@pytest.fixture
def receiver(folder: Path) -> Iterator[receive_backups.Receiver]:
    with receive_backups.Receiver(folder, YOU, port=0) as server:
        thread = threading.Thread(target=server.serve_forever, kwargs={"poll_interval": 0.01})
        thread.start()
        yield server
        server.shutdown()
        thread.join()


@pytest.fixture
def ask(receiver: receive_backups.Receiver):
    def _ask(method: str, path: str, body: bytes | None = None, login: str | None = YOU, headers: dict[str, str] | None = None):
        connection = http.client.HTTPConnection("127.0.0.1", receiver.server_address[1], timeout=10)
        sent = dict(headers or {})
        if login is not None:
            sent["Tailscale-User-Login"] = login
        try:
            connection.request(method, path, body=body, headers=sent)
            response = connection.getresponse()
            return response.status, response.read()
        finally:
            connection.close()

    return _ask


def files(folder: Path) -> list[str]:
    return sorted(p.name for p in folder.iterdir())


# Saving


def test_a_copy_is_saved_byte_for_byte_and_its_digest_comes_back(ask, folder: Path, copy: bytes) -> None:
    status, answer = ask("PUT", f"/backups/{NAME}", copy)
    assert status == 201
    assert json.loads(answer) == {"name": NAME, "sha256": hashlib.sha256(copy).hexdigest()}
    assert (folder / NAME).read_bytes() == copy
    assert files(folder) == [NAME]


def test_the_path_works_without_the_prefix_too(ask, folder: Path, copy: bytes) -> None:
    assert ask("PUT", f"/{NAME}", copy)[0] == 201
    assert ask("GET", f"/{NAME}") == (200, copy)
    assert len(json.loads(ask("GET", "/")[1])["copies"]) == 1


def test_the_same_copy_sent_twice_is_fine(ask, folder: Path, copy: bytes) -> None:
    ask("PUT", f"/backups/{NAME}", copy)
    status, answer = ask("PUT", f"/backups/{NAME}", copy)
    assert status == 200
    assert json.loads(answer)["sha256"] == hashlib.sha256(copy).hexdigest()
    assert files(folder) == [NAME]


def test_a_taken_name_is_never_written_over(ask, folder: Path, copy: bytes, tmp_path: Path) -> None:
    ask("PUT", f"/backups/{NAME}", copy)
    other = backup(tmp_path / "other.sqlite", note="another log")
    assert ask("PUT", f"/backups/{NAME}", other)[0] == 409
    assert (folder / NAME).read_bytes() == copy
    assert files(folder) == [NAME]


# Who is asking


@pytest.mark.parametrize("login", [None, "", "someone@example.com", "you@example.com.evil", "you@example.com, someone@example.com"])
def test_anyone_else_is_refused(ask, folder: Path, copy: bytes, login: str | None) -> None:
    (folder / LATER).write_bytes(copy)
    assert ask("PUT", f"/backups/{NAME}", copy, login=login)[0] == 403
    for path in ("/backups/", f"/backups/{LATER}"):
        status, answer = ask("GET", path, login=login)
        assert status == 403
        assert b"BHealthy-auto" not in answer
    assert files(folder) == [LATER]


def test_capitals_in_the_login_dont_matter(ask) -> None:
    assert ask("GET", "/backups/", login="You@Example.com")[0] == 200


def test_it_listens_on_this_computer_only(receiver: receive_backups.Receiver) -> None:
    assert receiver.server_address[0] == "127.0.0.1"


def test_a_refusal_is_heard_even_when_the_copy_is_large(ask, folder: Path) -> None:
    large = b"x" * (8 * 1024 * 1024)
    for _ in range(5):
        status, answer = ask("PUT", f"/backups/{NAME}", large, login="someone@example.com")
        assert (status, json.loads(answer)) == (403, {"error": "this computer doesn't know you"})
    assert files(folder) == []


# Names


BAD_NAMES = [
    "../plan.json",
    "..%2Fplan.json",
    f"../{NAME}",
    f"sub/{NAME}",
    f"..\\{NAME}",
    f"C:{NAME}",
    f"{NAME}?x=1",
    f"{NAME}.exe",
    f"{NAME}%00",
    f"{NAME}:stream",
    "notes.txt",
    "BHealthy-backup-2027-01-05.sqlite",
    "BHealthy-auto-2027-01-05-42-sessions.sqlite",
    "BHealthy-auto-2027-02-30-181502-42-sessions.sqlite",
    "BHealthy-auto-2027-01-05-251502-42-sessions.sqlite",
    "BHealthy-auto-2027-01-05-181502-042-sessions.sqlite",
    "BHealthy-auto-2027-01-05-181502-1-sessions.sqlite",
    "BHealthy-auto-2027-01-05-181502-42-session.sqlite",
]


@pytest.mark.parametrize("name", BAD_NAMES)
def test_any_other_name_is_refused(ask, folder: Path, copy: bytes, tmp_path: Path, name: str) -> None:
    before = {p for p in tmp_path.rglob("*")}
    assert ask("PUT", f"/backups/{name}", copy)[0] == 400
    assert ask("GET", f"/backups/{name}")[0] == 404
    assert {p for p in tmp_path.rglob("*")} == before


@pytest.mark.parametrize("count", ["0-sessions", "1-session", "2-sessions", "1200-sessions"])
def test_every_count_the_app_writes_is_a_name(count: str) -> None:
    assert receive_backups.is_copy_name(f"BHealthy-auto-2027-01-05-000000-{count}.sqlite")


# Files that aren't whole copies


def test_files_that_arent_whole_backups_are_refused(ask, folder: Path, copy: bytes, tmp_path: Path) -> None:
    damaged = bytearray(copy)
    damaged[8192:12288] = b"\xff" * 4096
    bad = {
        "nothing": b"",
        "text": b"weight,reps\n100,8\n",
        "another app's": backup(tmp_path / "other-app.sqlite", application_id=7),
        "half of one": copy[: len(copy) // 2],
        "damaged inside": bytes(damaged),
        "broken keys": backup(tmp_path / "keys.sqlite", broken_key=True),
    }
    for what, body in bad.items():
        assert ask("PUT", f"/backups/{NAME}", body)[0] == 422, what
        assert files(folder) == [], what


def test_a_connection_that_drops_leaves_no_partial_file(receiver: receive_backups.Receiver, folder: Path, copy: bytes) -> None:
    with socket.create_connection(receiver.server_address, timeout=10) as phone:
        head = f"PUT /backups/{NAME} HTTP/1.1\r\nHost: x\r\nTailscale-User-Login: {YOU}\r\nContent-Length: {len(copy)}\r\n\r\n"
        phone.sendall(head.encode() + copy[:1000])
        phone.shutdown(socket.SHUT_WR)
        assert b" 400 " in phone.recv(1000).split(b"\r\n")[0]
    assert files(folder) == []


def test_a_copy_over_the_limit_is_refused_before_its_read(receiver: receive_backups.Receiver, folder: Path) -> None:
    with socket.create_connection(receiver.server_address, timeout=10) as phone:
        length = receive_backups.MAX_BYTES + 1
        phone.sendall(f"PUT /backups/{NAME} HTTP/1.1\r\nHost: x\r\nTailscale-User-Login: {YOU}\r\nContent-Length: {length}\r\n\r\n".encode())
        assert b" 413 " in phone.recv(1000).split(b"\r\n")[0]
    assert files(folder) == []


def test_a_copy_without_a_size_is_refused(ask, folder: Path) -> None:
    assert ask("PUT", f"/backups/{NAME}", headers={"Transfer-Encoding": "chunked"})[0] == 411
    assert ask("PUT", f"/backups/{NAME}", headers={"Content-Length": "-5"})[0] == 411
    assert files(folder) == []


def test_a_nearly_full_disk_is_left_alone(ask, folder: Path, copy: bytes, monkeypatch: pytest.MonkeyPatch) -> None:
    usage = receive_backups.shutil.disk_usage(folder)._replace(free=receive_backups.KEEP_FREE_BYTES)
    monkeypatch.setattr(receive_backups.shutil, "disk_usage", lambda _: usage)
    assert ask("PUT", f"/backups/{NAME}", copy)[0] == 507
    assert files(folder) == []


def test_a_write_that_fails_leaves_nothing_and_says_so(ask, folder: Path, copy: bytes, monkeypatch: pytest.MonkeyPatch) -> None:
    def fail(_: int) -> None:
        raise OSError("the disk is gone")

    monkeypatch.setattr(receive_backups.os, "fsync", fail)
    assert ask("PUT", f"/backups/{NAME}", copy)[0] == 500
    assert files(folder) == []


# Listing and reading


def test_the_list_holds_the_copies_and_nothing_else(ask, folder: Path, copy: bytes) -> None:
    assert json.loads(ask("GET", "/backups/")[1]) == {"copies": []}
    for name in (LATER, NAME):
        ask("PUT", f"/backups/{name}", copy)
    (folder / "notes.txt").write_text("mine")
    status, answer = ask("GET", "/backups/")
    assert status == 200
    assert json.loads(answer) == {"copies": [{"name": NAME, "bytes": len(copy)}, {"name": LATER, "bytes": len(copy)}]}
    assert ask("GET", "/backups/notes.txt")[0] == 404


def test_a_copy_reads_back_byte_for_byte(ask, copy: bytes) -> None:
    ask("PUT", f"/backups/{NAME}", copy)
    assert ask("GET", f"/backups/{NAME}") == (200, copy)
    assert ask("GET", f"/backups/{LATER}")[0] == 404


@pytest.mark.parametrize("method", ["DELETE", "POST", "PATCH", "MOVE"])
def test_nothing_else_can_be_asked(ask, folder: Path, copy: bytes, method: str) -> None:
    ask("PUT", f"/backups/{NAME}", copy)
    assert ask(method, f"/backups/{NAME}")[0] == 501
    assert (folder / NAME).read_bytes() == copy


def test_a_dropped_connection_is_no_news_but_a_bug_is(receiver: receive_backups.Receiver, capsys: pytest.CaptureFixture[str]) -> None:
    for error, is_shown in [(ConnectionResetError("gone"), False), (ValueError("a bug"), True)]:
        try:
            raise error
        except (ConnectionError, ValueError):
            receiver.handle_error(None, ("127.0.0.1", 1))
        assert (str(error) in capsys.readouterr().err) == is_shown


# Starting


def test_starting_clears_drafts_and_nothing_else(folder: Path, copy: bytes) -> None:
    (folder / f"{receive_backups.DRAFT_PREFIX}abc").write_bytes(b"half")
    (folder / NAME).write_bytes(copy)
    (folder / "notes.txt").write_text("mine")
    receive_backups.Copies(folder)
    assert files(folder) == [NAME, "notes.txt"]


def test_a_missing_folder_or_a_taken_port_stops_it(receiver: receive_backups.Receiver, folder: Path, capsys: pytest.CaptureFixture[str]) -> None:
    assert receive_backups.main([str(folder / "nowhere"), "--login", YOU]) == 2
    assert "no such folder" in capsys.readouterr().out
    assert receive_backups.main([str(folder), "--login", YOU, "--port", str(receiver.server_address[1])]) == 2
    assert "already running" in capsys.readouterr().out


def test_it_runs_as_a_program_in_isolated_mode(folder: Path, copy: bytes) -> None:
    program = subprocess.Popen(
        [sys.executable, "-I", receive_backups.__file__, str(folder), "--login", YOU, "--port", "0"],
        stdout=subprocess.PIPE,
        text=True,
    )
    try:
        port = int(re.search(r":(\d+)$", program.stdout.readline().strip()).group(1))
        connection = http.client.HTTPConnection("127.0.0.1", port, timeout=10)
        connection.request("PUT", f"/backups/{NAME}", body=copy, headers={"Tailscale-User-Login": YOU})
        assert connection.getresponse().status == 201
        connection.close()
        assert program.stdout.readline().strip() == f"saved: {NAME}"
    finally:
        program.terminate()
        program.wait(timeout=10)
        program.stdout.close()
    assert (folder / NAME).read_bytes() == copy
