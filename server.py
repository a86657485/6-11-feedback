"""HTTP server for lesson 11. Never binds classroom ports. Teacher is /teacher only."""

from __future__ import annotations

import json
import os
import socket
import sys
import traceback
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import parse_qs, urlparse

from roster_loader import resolve_roster
from scoring import HINT_QUOTA, KNOWLEDGE_LINE_NOTE, REWARD_LINE_NOTE, HINT_NOTE
from stations import public_station_bootstrap
from store import CLASS_COUNTS, Store, now

ROOT = Path(__file__).resolve().parent
STATIC = ROOT / "static"
GODOT_EXPORT = ROOT / "godot" / "export" / "web"
# 禁课堂端口；也不占曾用课堂服务
FORBIDDEN_PORTS = {8797, 8809, 8766, 8878, 8782, 8830, 8829}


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

    def send_json(self, code: int, payload, ctype="application/json; charset=utf-8"):
        data = payload if isinstance(payload, (bytes, bytearray)) else _json_bytes(payload)
        self.send_response(code)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(data)))
        self.send_header("Cache-Control", "no-store")
        self.send_header("X-Lesson", "g6l11")
        self.end_headers()
        self.wfile.write(data)

    def send_file(self, path: Path, ctype: str | None = None):
        if not path.is_file():
            return self.send_json(404, {"error": "not found"})
        data = path.read_bytes()
        guess = ctype or {
            ".html": "text/html; charset=utf-8",
            ".js": "application/javascript; charset=utf-8",
            ".css": "text/css; charset=utf-8",
            ".json": "application/json; charset=utf-8",
            ".png": "image/png",
            ".wasm": "application/wasm",
            ".pck": "application/octet-stream",
            ".svg": "image/svg+xml",
            ".mp4": "video/mp4",
            ".ogv": "video/ogg",
        }.get(path.suffix, "application/octet-stream")
        self.send_response(200)
        self.send_header("Content-Type", guess)
        self.send_header("Content-Length", str(len(data)))
        if path.suffix in {".wasm", ".pck", ".js", ".mp4"}:
            self.send_header("Cache-Control", "no-cache")
        # Cross-origin isolation off for older Chrome (Win7) compatibility.
        self.end_headers()
        self.wfile.write(data)

    def do_OPTIONS(self):
        self.send_response(204)
        self.send_header("Access-Control-Allow-Origin", "*")
        self.send_header("Access-Control-Allow-Headers", "Content-Type, X-Token, Authorization")
        self.send_header("Access-Control-Allow-Methods", "GET, POST, OPTIONS")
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
            if path == "/api/teacher" or path == "/api/teacher.json":
                return self.send_json(200, self._teacher_payload())
            if path == "/api/teacher.csv":
                return self.send_json(200, self._teacher_csv().encode(), "text/csv; charset=utf-8")
            if path == "/api/state":
                sid = app.store.auth(self._token())
                return self.send_json(200, app.store.public_state(sid))
            if path == "/api/exam":
                import bank
                sid = app.store.auth(self._token())
                state = app.store.public_state(sid)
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
            if path in {"/teacher", "/teacher/"}:
                return self.send_file(STATIC / "teacher.html")
            if path in {"/reward-pending", "/reward-pending/", "/reward", "/reward/"}:
                # 奖励壳未对齐：只给说明页，不提供未对齐可玩成品
                return self.send_file(STATIC / "reward_pending.html")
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
                class_id = str(body.get("classId") or "")
                if class_id not in CLASS_COUNTS:
                    return self.send_json(400, {"error": "unknown class"})
                app.store.set_class_exam(class_id, bool(body.get("closed")))
                return self.send_json(200, {"ok": True, "classId": class_id, "closed": bool(body.get("closed"))})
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

    def _teacher_csv(self) -> str:
        rows = self.app.store.overview()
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
        lines = [",".join(headers)]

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

            lines.append(
                ",".join(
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
                )
            )
        return "\n".join(lines) + "\n"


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


def make_server(app: Application, host: str, port: int) -> ThreadingHTTPServer:
    class Bound(Handler):
        pass

    Bound.app = app
    httpd = ThreadingHTTPServer((host, port), Bound)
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
        )
    )
    try:
        httpd.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        httpd.server_close()


if __name__ == "__main__":
    main()
