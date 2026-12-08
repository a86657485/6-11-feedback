"""HTTP server for lesson 11. Never binds classroom ports. Teacher is /teacher only."""

from __future__ import annotations

import csv
import gzip
import io
import json
import os
import re
import socket
import sys
import threading
import traceback
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import parse_qs, unquote, urlparse

from roster_loader import resolve_roster
from scoring import HINT_QUOTA, KNOWLEDGE_LINE_NOTE, REWARD_LINE_NOTE, HINT_NOTE
from stations import public_station_bootstrap
from store import CLASS_COUNTS, Store, now

ROOT = Path(__file__).resolve().parent
STATIC = ROOT / "static"
GODOT_EXPORT = ROOT / "godot" / "export" / "web"
INTRO_DIR = ROOT / "intro"
# 禁课堂端口；也不占曾用课堂服务
FORBIDDEN_PORTS = {8797, 8809, 8766, 8878, 8782, 8830, 8829}
GZIP_EXTS = {".wasm", ".js", ".css", ".html", ".svg", ".json"}
_ASSET_CACHE_LOCK = threading.Lock()
_ASSET_CACHE: dict[str, tuple[int, int, str, bytes]] = {}
_CHUNK_SIZE = 131072  # 128 KB streaming chunks


def ensure_gzip(path: Path) -> Path | None:
    if not path.is_file() or path.suffix.lower() not in GZIP_EXTS:
        return None
    gz = path.with_name(path.name + ".gz")
    try:
        st = path.stat()
        if st.st_size < 1024:
            return None
        if gz.is_file() and gz.stat().st_mtime >= st.st_mtime and gz.stat().st_size > 0:
            return gz if gz.stat().st_size < int(st.st_size * 0.95) else None
        tmp = gz.with_name(gz.name + ".tmp")
        with path.open("rb") as fin, gzip.open(tmp, "wb", compresslevel=6) as fout:
            while True:
                buf = fin.read(262144)
                if not buf:
                    break
                fout.write(buf)
        os.replace(tmp, gz)
        if gz.stat().st_size >= int(st.st_size * 0.95):
            try:
                gz.unlink()
            except OSError:
                pass
            return None
        return gz
    except OSError:
        return None


def warm_gzip() -> None:
    for base in (GODOT_EXPORT, STATIC):
        if not base.is_dir():
            continue
        for p in base.rglob("*"):
            if not p.is_file():
                continue
            ext = p.suffix.lower()
            if ext in GZIP_EXTS:
                gz = ensure_gzip(p)
                if gz is not None and gz.is_file():
                    _cached_bytes(gz)
            elif ext == ".pck":
                _cached_bytes(p)


def _cached_bytes(path: Path) -> tuple[str, bytes]:
    st = path.stat()
    key = str(path)
    mtime_ns = st.st_mtime_ns
    size = st.st_size
    with _ASSET_CACHE_LOCK:
        hit = _ASSET_CACHE.get(key)
        if hit and hit[0] == mtime_ns and hit[1] == size:
            return hit[2], hit[3]
    data = path.read_bytes()
    etag = f'"{size:x}-{mtime_ns:x}"'
    # Cache files up to 20MB in shared read-only memory so 55 concurrent clients share 1 buffer.
    if size <= 20 * 1024 * 1024:
        with _ASSET_CACHE_LOCK:
            _ASSET_CACHE[key] = (mtime_ns, size, etag, data)
    return etag, data


def public_config(test_mode: bool) -> dict:
    return {
        "lesson": "g6l11",
        "title": "通过反馈知效果",
        "testMode": test_mode,
        "hintQuota": HINT_QUOTA,
        "hintNote": HINT_NOTE,
        "knowledgeLine": KNOWLEDGE_LINE_NOTE,
        "rewardLine": REWARD_LINE_NOTE,
        "mastery": None,
        "starRule": "pending_alignment_embed_detect_compare_feedback_PENDING_REVIEW",
        "engine": "godot4-web",
        "classroomReady": False,
        "reviewStatus": "not_independently_reviewed",
        "shell": "campus_drink_and_hotmeal_just_usable",
        "stations": public_station_bootstrap(),
        "videos": {
            "H": "videos/FLOW-I_VID-INTRO-COMPARE.mp4",
            "I": "videos/FLOW-A_VID-HOOK-CAMPUS.mp4",
            "J": "videos/FLOW-S2_VID-S2-HUMAN-FEEDBACK.mp4",
            "K": "videos/FLOW-S3-EDGE_VID-S3-FEEDBACK-EDGE.mp4",
            "L": "videos/FLOW-S3-SIM_VID-S3-SIM-FEEDBACK.mp4",
            "S1": "videos/FLOW-S1_VID-S1-POUR-FEEDBACK.mp4",
            "S3_LOOP": "videos/FLOW-S3-LOOP_VID-S3-CLOSED-LOOP.mp4",
            "note": "点播才播、可暂停；K 与 L 分列；播完≠过关；S3-01 不作 K 底。",
        },
    }


class Application:
    def __init__(self, data_dir: str, test_mode: bool = True, formal: bool = False):
        roster, is_test = resolve_roster(test_mode=test_mode, formal=formal and not test_mode)
        self.test_mode = is_test
        self.store = Store(data_dir, roster, test_mode=is_test)


def _json_bytes(payload) -> bytes:
    return json.dumps(payload, ensure_ascii=False).encode()


class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"
    app: Application

    def log_message(self, fmt, *args):
        sys.stderr.write("[%s] %s\n" % (now(), fmt % args))

    def _token(self) -> str:
        return self.headers.get("X-Token") or self.headers.get("Authorization", "").removeprefix("Bearer ").strip()

    def _body(self) -> dict:
        length = int(self.headers.get("Content-Length") or 0)
        raw = self.rfile.read(length) if length else b"{}"
        if not raw:
            return {}
        return json.loads(raw.decode())

    def _write_bytes(self, data: bytes) -> None:
        try:
            mv = memoryview(data)
            for off in range(0, len(mv), _CHUNK_SIZE):
                self.wfile.write(mv[off : off + _CHUNK_SIZE])
        except (BrokenPipeError, ConnectionResetError):
            pass

    def send_json(self, code: int, payload, ctype="application/json; charset=utf-8"):
        data = payload if isinstance(payload, (bytes, bytearray)) else _json_bytes(payload)
        self.send_response(code)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(data)))
        self.send_header("Cache-Control", "no-store")
        self.send_header("X-Lesson", "g6l11")
        self.end_headers()
        self._write_bytes(data)

    def send_file(self, path: Path, ctype: str | None = None, head_only: bool = False):
        if not path.is_file():
            return self.send_json(404, {"error": "not found"})
        ext = path.suffix.lower()
        guess = ctype or {
            ".html": "text/html; charset=utf-8",
            ".js": "application/javascript; charset=utf-8",
            ".css": "text/css; charset=utf-8",
            ".json": "application/json; charset=utf-8",
            ".png": "image/png",
            ".jpg": "image/jpeg",
            ".jpeg": "image/jpeg",
            ".webp": "image/webp",
            ".ico": "image/x-icon",
            ".wasm": "application/wasm",
            ".pck": "application/octet-stream",
            ".svg": "image/svg+xml",
            ".woff": "font/woff",
            ".woff2": "font/woff2",
            ".ttf": "font/ttf",
            ".otf": "font/otf",
            ".mp4": "video/mp4",
            ".ogv": "video/ogg",
        }.get(ext, "application/octet-stream")
        range_header = self.headers.get("Range")
        if range_header:
            size = path.stat().st_size
            if size > 0:
                m = re.match(r"bytes=(\d*)-(\d*)", range_header.strip())
                if m:
                    start_s, end_s = m.group(1), m.group(2)
                    start = int(start_s) if start_s else 0
                    end = int(end_s) if end_s else size - 1
                    if not start_s and end_s:
                        start = max(0, size - int(end_s))
                        end = size - 1
                    if start >= size or start > end:
                        self.send_response(416)
                        self.send_header("Content-Range", f"bytes */{size}")
                        self.send_header("Content-Length", "0")
                        self.end_headers()
                        return
                    end = min(end, size - 1)
                    length = end - start + 1
                    with path.open("rb") as f:
                        f.seek(start)
                        chunk = f.read(length)
                    self.send_response(206)
                    self.send_header("Content-Type", guess)
                    self.send_header("Accept-Ranges", "bytes")
                    self.send_header("Content-Range", f"bytes {start}-{end}/{size}")
                    self.send_header("Content-Length", str(len(chunk)))
                    self.send_header("Cache-Control", "public, max-age=3600")
                    self.end_headers()
                    if not head_only:
                        self._write_bytes(chunk)
                    return

        accept_enc = (self.headers.get("Accept-Encoding") or "").lower()
        use_gz = False
        serve_path = path
        if "gzip" in accept_enc and ext in GZIP_EXTS:
            gz_path = ensure_gzip(path)
            if gz_path is not None and gz_path.is_file():
                serve_path = gz_path
                use_gz = True

        st = serve_path.stat()
        etag = f'"{st.st_size:x}-{st.st_mtime_ns:x}{"-gz" if use_gz else ""}"'
        inm = (self.headers.get("If-None-Match") or "").strip()
        cache_ctrl = "public, no-cache" if ext == ".html" else "public, max-age=3600"
        if inm and (inm == etag or inm == "*"):
            self.send_response(304)
            self.send_header("ETag", etag)
            self.send_header("Cache-Control", cache_ctrl)
            if use_gz:
                self.send_header("Vary", "Accept-Encoding")
            self.send_header("Content-Length", "0")
            self.end_headers()
            return

        _, data = _cached_bytes(serve_path)
        self.send_response(200)
        self.send_header("Content-Type", guess)
        self.send_header("Accept-Ranges", "bytes")
        self.send_header("ETag", etag)
        self.send_header("Cache-Control", cache_ctrl)
        if use_gz:
            self.send_header("Content-Encoding", "gzip")
            self.send_header("Vary", "Accept-Encoding")
        self.send_header("Content-Length", str(len(data)))
        # Cross-origin isolation off for older Chrome (Win7) compatibility.
        self.end_headers()
        if not head_only:
            self._write_bytes(data)

    def _resolve_intro_file(self, path: str) -> Path | None:
        if not INTRO_DIR.is_dir():
            return None
        if path in {"/intro/", "/intro/index.html", "/intro/intro.html"}:
            target = INTRO_DIR / "intro.html"
            return target if target.is_file() else None
        if path.startswith("/intro/"):
            rel = unquote(path[len("/intro/") :]).lstrip("/")
            if not rel:
                target = INTRO_DIR / "intro.html"
                return target if target.is_file() else None
            base = INTRO_DIR.resolve()
            candidate = (base / rel).resolve()
            if str(candidate).startswith(str(base) + os.sep) and candidate.is_file():
                return candidate
        return None

    def _send_redirect(self, location: str):
        self.send_response(302)
        self.send_header("Location", location)
        self.send_header("Content-Length", "0")
        self.end_headers()

    def do_HEAD(self):
        parsed = urlparse(self.path)
        path = parsed.path
        try:
            if path == "/":
                index = GODOT_EXPORT / "index.html"
                return self.send_file(index if index.is_file() else (STATIC / "student.html"), head_only=True)
            if path == "/intro":
                loc = "/intro/" + (f"?{parsed.query}" if parsed.query else "")
                return self._send_redirect(loc)
            if path.startswith("/intro/"):
                intro_file = self._resolve_intro_file(path)
                if intro_file is not None:
                    return self.send_file(intro_file, head_only=True)
                self.send_response(404)
                self.send_header("Content-Length", "0")
                self.end_headers()
                return
            if path in {"/teacher", "/teacher/", "/teacher/index.html"}:
                return self.send_file(STATIC / "teacher.html", head_only=True)
            if path in {"/teacher/test.html", "/teacher/answers"}:
                return self.send_file(STATIC / "teacher_test.html", head_only=True)
            if path.startswith("/static/"):
                return self.send_file(STATIC / path[len("/static/") :], head_only=True)
            if path.startswith("/assets/"):
                candidate = (ROOT / "godot" / path.lstrip("/")).resolve()
                base = (ROOT / "godot" / "assets").resolve()
                if str(candidate).startswith(str(base)) and candidate.is_file():
                    return self.send_file(candidate, head_only=True)
            rel = path.lstrip("/")
            for base in (GODOT_EXPORT, STATIC):
                candidate = (base / rel).resolve()
                if str(candidate).startswith(str(base.resolve())) and candidate.is_file():
                    return self.send_file(candidate, head_only=True)
            self.send_response(404)
            self.send_header("Content-Length", "0")
            self.end_headers()
        except Exception:
            self.send_response(500)
            self.send_header("Content-Length", "0")
            self.end_headers()

    def do_OPTIONS(self):
        self.send_response(204)
        self.send_header("Access-Control-Allow-Origin", "*")
        self.send_header("Access-Control-Allow-Headers", "Content-Type, X-Token, Authorization")
        self.send_header("Access-Control-Allow-Methods", "GET, POST, OPTIONS")
        self.send_header("Content-Length", "0")
        self.end_headers()

    def do_GET(self):
        parsed = urlparse(self.path)
        path = parsed.path
        qs = parse_qs(parsed.query)
        app = self.app
        try:
            if path == "/api/health":
                return self.send_json(
                    200,
                    {
                        "ok": True,
                        "lesson": "g6l11",
                        "testMode": app.test_mode,
                        "classroomReady": False,
                        "at": now(),
                    },
                )
            if path == "/api/config":
                return self.send_json(200, public_config(app.test_mode))
            if path == "/api/roster":
                class_id = (qs.get("classId") or [None])[0]
                students = list(app.store.roster)
                if class_id:
                    students = [s for s in students if s["classId"] == class_id]
                public = [{"id": s["id"], "classId": s["classId"], "name": s["name"]} for s in students]
                return self.send_json(
                    200,
                    {
                        "testMode": app.test_mode,
                        "formalRosterReady": not app.test_mode,
                        "classes": CLASS_COUNTS,
                        "students": public,
                    },
                )
            if path == "/api/reward/leaderboard":
                class_id = (qs.get("class_id") or qs.get("classId") or [None])[0]
                if class_id and class_id not in CLASS_COUNTS:
                    return self.send_json(400, {"error": "unknown class"})
                try:
                    limit = int((qs.get("limit") or ["10"])[0])
                except (TypeError, ValueError):
                    limit = 10
                return self.send_json(200, app.store.reward_leaderboard(class_id, limit))
            if path == "/api/teacher" or path == "/api/teacher.json":
                return self.send_json(200, self._teacher_payload())
            if path == "/api/teacher/overview":
                class_id = (qs.get("class_id") or qs.get("classId") or [""])[0]
                return self.send_json(200, {"ok": True, "overview": app.store.teacher_overview(class_id)})
            if path == "/api/teacher/students":
                res = app.store.teacher_students(
                    class_id=(qs.get("class_id") or qs.get("classId") or [""])[0],
                    name=(qs.get("name") or [""])[0],
                    goal=(qs.get("goal") or [""])[0],
                    evidence=(qs.get("evidence") or ["all"])[0],
                    support=(qs.get("support") or ["all"])[0],
                    status=(qs.get("status") or ["all"])[0],
                    band=(qs.get("band") or ["all"])[0],
                )
                return self.send_json(200, {"ok": True, "count": res["count"], "students": res["students"]})
            if path == "/api/teacher/answers":
                import bank
                items = [
                    {
                        "id": q["id"],
                        "code": q.get("code"),
                        "tier": q.get("tier"),
                        "type": q.get("type"),
                        "goal": q.get("goal"),
                        "prompt": q.get("prompt"),
                        "answer": q.get("answer"),
                        "explain": q.get("explain"),
                        "misconception": q.get("misconception"),
                    }
                    for q in bank.BANK
                ]
                return self.send_json(200, {"ok": True, "items": items})
            if path == "/api/teacher.csv" or path == "/api/teacher/export.csv":
                class_id = (qs.get("class_id") or qs.get("classId") or [""])[0]
                csv_text = self._teacher_csv(class_id)
                data = ("\ufeff" + csv_text).encode("utf-8") if path == "/api/teacher/export.csv" else csv_text.encode("utf-8")
                self.send_response(200)
                self.send_header("Content-Type", "text/csv; charset=utf-8")
                if path == "/api/teacher/export.csv":
                    fname = f"g6l11_{class_id or 'all'}.csv"
                    self.send_header("Content-Disposition", f'attachment; filename="{fname}"')
                self.send_header("Content-Length", str(len(data)))
                self.send_header("Cache-Control", "no-store")
                self.send_header("X-Lesson", "g6l11")
                self.end_headers()
                self._write_bytes(data)
                return
            if path == "/api/state":
                sid = app.store.auth(self._token())
                return self.send_json(200, app.store.public_state(sid))
            if path == "/api/exam":
                import bank
                sid = app.store.auth(self._token())
                state = app.store.public_state(sid)
                if state.get("examClosedByTeacher"):
                    return self.send_json(403, {"error": "老师已暂停本班考核，请等待重新开放。"})
                if not state["examUnlocked"]:
                    return self.send_json(403, {"error": "exam locked"})
                include = (qs.get("challenge") or ["0"])[0] in {"1", "true", "yes"}
                paper = bank.public_paper(sid, include_challenge=include)
                return self.send_json(
                    200,
                    {
                        "questions": paper,
                        "includeChallenge": include,
                        "reviewStatus": "draft_pending_independent_review",
                    },
                )
            if path in {"/teacher", "/teacher/", "/teacher/index.html"}:
                return self.send_file(STATIC / "teacher.html")
            if path in {"/teacher/test.html", "/teacher/answers"}:
                return self.send_file(STATIC / "teacher_test.html")
            if path == "/teacher/teacher.css":
                return self.send_file(STATIC / "teacher.css")
            if path == "/teacher/teacher.js":
                return self.send_file(STATIC / "teacher.js")
            if path in {"/reward-pending", "/reward-pending/", "/reward", "/reward/"}:
                # 奖励壳未对齐：只给说明页，不提供未对齐可玩成品
                return self.send_file(STATIC / "reward_pending.html")
            if path == "/intro":
                loc = "/intro/" + (f"?{parsed.query}" if parsed.query else "")
                return self._send_redirect(loc)
            if path.startswith("/intro/"):
                intro_file = self._resolve_intro_file(path)
                if intro_file is not None:
                    return self.send_file(intro_file)
                return self.send_json(404, {"error": "not found"})
            if path == "/":
                index = GODOT_EXPORT / "index.html"
                if index.is_file():
                    return self.send_file(index)
                return self.send_file(STATIC / "student.html")
            if path.startswith("/static/"):
                return self.send_file(STATIC / path[len("/static/") :])
            # Serve godot assets for video/image preview alongside export
            if path.startswith("/assets/"):
                candidate = (ROOT / "godot" / path.lstrip("/")).resolve()
                base = (ROOT / "godot" / "assets").resolve()
                if str(candidate).startswith(str(base)) and candidate.is_file():
                    return self.send_file(candidate)
            rel = path.lstrip("/")
            for base in (GODOT_EXPORT, STATIC):
                candidate = (base / rel).resolve()
                if str(candidate).startswith(str(base.resolve())) and candidate.is_file():
                    return self.send_file(candidate)
            return self.send_json(404, {"error": "not found"})
        except ValueError as e:
            return self.send_json(400, {"error": str(e)})
        except Exception:
            traceback.print_exc()
            return self.send_json(500, {"error": "server"})

    def do_POST(self):
        parsed = urlparse(self.path)
        path = parsed.path
        app = self.app
        try:
            body = self._body()
            if path == "/api/login":
                result = app.store.login(
                    class_id=str(body.get("classId") or ""),
                    student_id=body.get("studentId"),
                    display_name=body.get("displayName"),
                    guest=bool(body.get("guest")),
                )
                return self.send_json(200, result)
            if path == "/api/logout":
                app.store.logout(self._token() or body.get("token") or "")
                return self.send_json(200, {"ok": True})
            if path == "/api/intro":
                sid = app.store.auth(self._token())
                return self.send_json(200, app.store.mark_intro(sid))
            if path == "/api/station":
                sid = app.store.auth(self._token())
                return self.send_json(200, app.store.submit_station(sid, body.get("station"), body.get("payload") or {}))
            if path == "/api/station/reset":
                sid = app.store.auth(self._token())
                return self.send_json(200, app.store.reset_station(sid, body.get("station")))
            if path == "/api/hint":
                sid = app.store.auth(self._token())
                return self.send_json(
                    200,
                    app.store.use_hint(sid, body.get("station") or "exam", int(body.get("misses") or 1)),
                )
            if path == "/api/exam/submit":
                sid = app.store.auth(self._token())
                return self.send_json(
                    200,
                    app.store.submit_exam(sid, body.get("responses") or {}, completed=bool(body.get("completed", True))),
                )
            if path == "/api/reward/event":
                sid = app.store.auth(self._token())
                return self.send_json(200, app.store.update_reward(sid, body.get("progress") or body))
            if path == "/api/redeem":
                sid = app.store.auth(self._token())
                return self.send_json(200, app.store.redeem(sid, body.get("itemId") or ""))
            if path == "/api/teacher/exam-close":
                class_id = str(body.get("class_id") or body.get("classId") or "")
                if class_id not in CLASS_COUNTS:
                    return self.send_json(400, {"error": "unknown class"})
                closed = bool(body.get("closed"))
                app.store.set_class_exam(class_id, closed)
                return self.send_json(200, {"ok": True, "class_id": class_id, "classId": class_id, "closed": closed})
            if path == "/api/teacher/reset-students":
                ids = body.get("student_ids") or body.get("studentIds") or []
                if not isinstance(ids, list) or not ids:
                    return self.send_json(400, {"error": "student_ids required"})
                res = app.store.reset_students(ids)
                return self.send_json(200, res)
            return self.send_json(404, {"error": "not found"})
        except ValueError as e:
            return self.send_json(400, {"error": str(e)})
        except Exception:
            traceback.print_exc()
            return self.send_json(500, {"error": "server"})

    def _teacher_payload(self) -> dict:
        rows = self.app.store.overview()
        return {
            "testMode": self.app.test_mode,
            "classroomReady": False,
            "denominators": CLASS_COUNTS,
            "students": rows,
            "knowledgeLine": KNOWLEDGE_LINE_NOTE,
            "rewardLine": REWARD_LINE_NOTE,
            "hintQuota": HINT_QUOTA,
            "at": now(),
        }

    def _teacher_csv(self, class_id: str = "") -> str:
        rows = self.app.store.overview()
        if class_id and class_id in CLASS_COUNTS:
            rows = [r for r in rows if r.get("classId") == class_id]
        headers = [
            "classId",
            "displayName",
            "studentId",
            "guest",
            "s1",
            "s2",
            "s3",
            "examUnlocked",
            "baseCorrect",
            "challengeCorrect",
            "knowledgePassed",
            "rewardEligible",
            "hintUsed",
            "absent",
            "latestAt",
        ]
        buf = io.StringIO()
        writer = csv.writer(buf, lineterminator="\n")
        writer.writerow(headers)

        def sort_key(r):
            return (0 if not r["absent"] else 1, r.get("classId") or "", r.get("displayName") or "")

        for r in sorted(rows, key=sort_key):
            st = r["stations"]

            def cell(v):
                if v is None:
                    return ""
                if isinstance(v, bool):
                    return "1" if v else "0"
                return str(v)

            writer.writerow(
                [
                    cell(x)
                    for x in [
                        r.get("classId"),
                        r.get("displayName"),
                        r.get("studentId"),
                        r.get("guest"),
                        st.get("station1"),
                        st.get("station2"),
                        st.get("station3"),
                        r.get("examUnlocked"),
                        r.get("baseCorrect"),
                        r.get("challengeCorrect"),
                        r.get("knowledgePassed"),
                        r.get("rewardEligible"),
                        r.get("hintUsed"),
                        r.get("absent"),
                        r.get("latestAt"),
                    ]
                ]
            )
        return buf.getvalue()


def bind_port(requested: int) -> int:
    if requested in FORBIDDEN_PORTS:
        raise SystemExit(f"refusing classroom port {requested}")
    if requested == 0:
        sock = socket.socket()
        sock.bind(("127.0.0.1", 0))
        port = sock.getsockname()[1]
        sock.close()
        if port in FORBIDDEN_PORTS:
            raise SystemExit("ephemeral port collided with a classroom port")
        return port
    return requested


class LessonHTTPServer(ThreadingHTTPServer):
    daemon_threads = True
    allow_reuse_address = True
    request_queue_size = 128


def make_server(app: Application, host: str, port: int) -> ThreadingHTTPServer:
    class Bound(Handler):
        pass

    Bound.app = app
    httpd = LessonHTTPServer((host, port), Bound)
    return httpd


def main():
    host = os.environ.get("G6L11_HOST", "127.0.0.1")
    raw_port = int(os.environ.get("G6L11_PORT", "0"))
    port = bind_port(raw_port)
    data_dir = os.environ.get("G6L11_DATA_DIR") or os.environ.get("DATA_DIR")
    if not data_dir:
        raise SystemExit("G6L11_DATA_DIR (or DATA_DIR) is required")
    test_mode = os.environ.get("G6L11_TEST_MODE", "1") not in {"0", "false", "no"}
    formal = os.environ.get("G6L11_FORMAL", "0") in {"1", "true", "yes"}
    if formal and test_mode:
        raise SystemExit("refuse formal roster while G6L11_TEST_MODE=1")
    warm_gzip()
    app = Application(data_dir, test_mode=test_mode, formal=formal)
    httpd = make_server(app, host, port)
    real = httpd.server_address[1]
    if real in FORBIDDEN_PORTS:
        httpd.server_close()
        raise SystemExit("refusing classroom port")
    print(
        json.dumps(
            {
                "ok": True,
                "host": host,
                "port": real,
                "dataDir": data_dir,
                "testMode": app.test_mode,
                "classroomReady": False,
            },
            ensure_ascii=False,
        ),
        flush=True,
    )
    try:
        httpd.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        httpd.server_close()


if __name__ == "__main__":
    main()
