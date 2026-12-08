import json
import os
import socket
import sys
import tempfile
import threading
import time
import unittest
from pathlib import Path

sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))

import bank
from roster_loader import load_formal
from server import Application, FORBIDDEN_PORTS, bind_port, make_server
from store import CLASS_COUNTS
from stations import evaluate


def free_port():
    s = socket.socket()
    s.bind(("127.0.0.1", 0))
    p = s.getsockname()[1]
    s.close()
    if p in FORBIDDEN_PORTS:
        return free_port()
    return p


class BankTests(unittest.TestCase):
    def test_counts_and_ids(self):
        self.assertEqual(len(bank.BASE_IDS), 16)
        self.assertEqual(len(bank.CHALLENGE_IDS), 4)
        self.assertEqual(bank.BASE_IDS[0], "g6l11-b01")
        self.assertEqual(bank.BASE_IDS[-1], "g6l11-b16")

    def test_public_hides_goal_and_answers(self):
        paper = bank.public_paper("test-601-01", True)
        blob = json.dumps(paper, ensure_ascii=False)
        for token in ("answer", "explain", "misconception", "goalTags"):
            self.assertNotIn('"%s"' % token, blob)
        for q in paper:
            self.assertNotIn("goal", q)
            self.assertNotIn("answer", q)
            self.assertNotIn("G1", q.get("prompt", ""))
            self.assertNotIn("K1", q.get("prompt", ""))
            self.assertNotIn("D1", q.get("prompt", ""))

    def test_grade_known_answers(self):
        self.assertTrue(bank.grade_item("g6l11-b01", "C"))
        self.assertFalse(bank.grade_item("g6l11-b01", "A"))
        self.assertTrue(bank.grade_item("g6l11-b14", "B"))
        self.assertTrue(bank.grade_item("g6l11-c04", "heat"))


class StationTests(unittest.TestCase):
    def test_s1_pass(self):
        payload = {
            "learnDone": True,
            "tableAnswers": {"blow": "touch_or_taste", "homework": "compare_answer"},
            "campusEventId": "CAMPUS-1",
            "campusProcessId": "try_adjust",
            "campusFeedbackId": "hand_temp",
        }
        self.assertTrue(evaluate("station1", payload)["passed"])

    def test_s2_pass(self):
        payload = {
            "learnDone": True,
            "q1": "check_clothes",
            "q2": "probe_food",
            "q3": "need_human",
            "q4Device": "temp_sensor",
            "q4Info": "temp_data",
        }
        self.assertTrue(evaluate("station2", payload)["passed"])

    def test_s3_rejects_drink(self):
        bad = {
            "diagramKind": "drink",
            "input": "setpoint_temp",
            "output": "heat_or_not",
            "detect": True,
            "edgeBack": True,
            "compute": "compare_then_command",
            "twoProcesses": ["detect", "compare"],
        }
        self.assertFalse(evaluate("station3", bad)["passed"])

    def test_s3_pass(self):
        good = {
            "diagramKind": "microwave",
            "input": "setpoint_temp",
            "output": "heat_or_not",
            "detect": True,
            "edgeBack": True,
            "compute": "compare_then_command",
            "replacedSetpoint": False,
            "twoProcesses": ["detect", "compare"],
        }
        self.assertTrue(evaluate("station3", good)["passed"])

    def test_station_options_not_all_first(self):
        from stations import public_station_bootstrap
        boot = public_station_bootstrap()
        s2 = boot["s2"]["options"]
        self.assertNotEqual(s2["q1"][0]["id"], "check_clothes")
        self.assertNotEqual(s2["q2"][0]["id"], "probe_food")
        self.assertNotEqual(s2["q3"][0]["id"], "need_human")
        s3 = boot["s3"]
        self.assertNotEqual(s3["inputOptions"][0]["id"], "setpoint_temp")
        self.assertNotEqual(s3["outputOptions"][0]["id"], "heat_or_not")
        self.assertNotEqual(s3["computeOptions"][0]["id"], "compare_then_command")


class HttpTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.data_dir = tempfile.mkdtemp(prefix="g6l11-test-")
        cls.port = free_port()
        cls.app = Application(cls.data_dir, test_mode=True, formal=False)
        cls.httpd = make_server(cls.app, "127.0.0.1", cls.port)
        cls.thread = threading.Thread(target=cls.httpd.serve_forever, daemon=True)
        cls.thread.start()
        time.sleep(0.15)

    @classmethod
    def tearDownClass(cls):
        cls.httpd.shutdown()
        cls.httpd.server_close()

    def _url(self, path):
        return "http://127.0.0.1:%s%s" % (self.port, path)

    def _req(self, method, path, body=None, token=None):
        import urllib.request
        data = None if body is None else json.dumps(body).encode()
        headers = {"Content-Type": "application/json"}
        if token:
            headers["X-Token"] = token
        req = urllib.request.Request(self._url(path), data=data, headers=headers, method=method)
        with urllib.request.urlopen(req, timeout=5) as resp:
            raw = resp.read().decode()
            return resp.status, json.loads(raw) if raw else {}

    def test_forbidden_ports(self):
        for p in FORBIDDEN_PORTS:
            with self.assertRaises(SystemExit):
                bind_port(p)

    def test_health_and_teacher(self):
        code, health = self._req("GET", "/api/health")
        self.assertEqual(code, 200)
        self.assertFalse(health["classroomReady"])
        code, teacher = self._req("GET", "/api/teacher")
        self.assertEqual(code, 200)
        blob = json.dumps(teacher, ensure_ascii=False)
        self.assertNotIn("incompleteCount", blob)

    def test_login_stations_exam_refresh_fields(self):
        _, login = self._req("POST", "/api/login", {"classId": "601", "studentId": "test-601-01"})
        token = login["token"]
        self._req("POST", "/api/intro", {}, token=token)
        s1 = {
            "learnDone": True,
            "tableAnswers": {"blow": "touch_or_taste", "homework": "compare_answer"},
            "campusEventId": "CAMPUS-1",
            "campusProcessId": "try_adjust",
            "campusFeedbackId": "hand_temp",
        }
        _, st = self._req("POST", "/api/station", {"station": "station1", "payload": s1}, token=token)
        self.assertTrue(st["stations"]["station1"]["verified"])
        _, st2 = self._req("GET", "/api/state", token=token)
        self.assertTrue(st2["stations"]["station1"]["verified"])
        s2 = {
            "learnDone": True,
            "q1": "check_clothes",
            "q2": "probe_food",
            "q3": "need_human",
            "q4Device": "temp_sensor",
            "q4Info": "temp_data",
        }
        self._req("POST", "/api/station", {"station": "station2", "payload": s2}, token=token)
        s3 = {
            "diagramKind": "microwave",
            "input": "setpoint_temp",
            "output": "heat_or_not",
            "detect": True,
            "edgeBack": True,
            "compute": "compare_then_command",
            "replacedSetpoint": False,
            "twoProcesses": ["detect", "compare"],
            "learnDone": True,
        }
        _, st3 = self._req("POST", "/api/station", {"station": "station3", "payload": s3}, token=token)
        self.assertTrue(st3["examUnlocked"])
        code, paper = self._req("GET", "/api/exam?challenge=1", token=token)
        self.assertEqual(code, 200)
        self.assertEqual(len(paper["questions"]), 20)
        responses = {}
        for q in paper["questions"]:
            qid = q["id"]
            full = bank.get(qid)
            ans = full["answer"]
            if full["type"] == "python_fill":
                responses[qid] = "heat"
            elif full["type"] == "match":
                responses[qid] = dict(ans)
            elif full["type"] in ("order", "blocks"):
                responses[qid] = list(ans)
            else:
                responses[qid] = ans
        _, result = self._req(
            "POST",
            "/api/exam/submit",
            {"responses": responses, "completed": True},
            token=token,
        )
        self.assertEqual(result["examResult"]["baseCorrect"], 16)
        self.assertTrue(result["examResult"]["knowledgePassed"])
        self.assertEqual(result["examResult"]["wrongItems"], [])

        # Submit a failing attempt to verify score feedback + answer explanations + retry support
        _, fail_res = self._req(
            "POST",
            "/api/exam/submit",
            {"responses": {"g6l11-b01": "A"}, "completed": True},
            token=token,
        )
        self.assertEqual(fail_res["examResult"]["baseCorrect"], 0)
        self.assertFalse(fail_res["examResult"]["knowledgePassed"])
        wrongs = fail_res["examResult"]["wrongItems"]
        self.assertEqual(len(wrongs), 16)
        self.assertEqual(wrongs[0]["code"], "B01")
        self.assertIn("液面", wrongs[0]["correctAnswer"])
        self.assertTrue(wrongs[0]["explain"])
        self.assertNotIn("misconception", wrongs[0])
        self.assertNotIn("goal", wrongs[0])

        # Retry with full correct answers again
        _, retry_res = self._req(
            "POST",
            "/api/exam/submit",
            {"responses": responses, "completed": True},
            token=token,
        )
        self.assertEqual(retry_res["examResult"]["baseCorrect"], 16)
        self.assertTrue(retry_res["examResult"]["knowledgePassed"])
        _, after = self._req("GET", "/api/state", token=token)
        self.assertEqual(after["baseCorrect"], 16)
        self.assertTrue(after["knowledgePassed"])
        code_rw, rw_state = self._req(
            "POST",
            "/api/reward/event",
            {"progress": {"level": 10, "totalLevels": 10, "maxClearedLevel": 10, "starsTotal": 27, "gate": 13, "score": 24, "totalLights": 180, "quizScore": 3, "quizCompleted": True, "completed": True}},
            token=token,
        )
        self.assertEqual(code_rw, 200)
        self.assertEqual(rw_state["rewardProgress"]["maxClearedLevel"], 10)
        self.assertEqual(rw_state["rewardProgress"]["totalLevels"], 10)
        self.assertTrue(rw_state["rewardProgress"]["completed"])
        self.assertTrue(rw_state["rewardProgress"]["quizCompleted"])
        _, redeem = self._req("POST", "/api/redeem", {"itemId": "x"}, token=token)
        self.assertFalse(redeem["ok"])
        import urllib.request
        with urllib.request.urlopen(self._url("/api/teacher.csv"), timeout=5) as resp:
            text = resp.read().decode()
        self.assertIn("classId", text.splitlines()[0])

    def test_range_video_and_webp_mime(self):
        import urllib.request
        req = urllib.request.Request(
            self._url("/assets/videos/FLOW-A_VID-HOOK-CAMPUS.mp4"),
            headers={"Range": "bytes=0-1023"},
        )
        with urllib.request.urlopen(req, timeout=5) as resp:
            self.assertEqual(resp.status, 206)
            self.assertEqual(resp.headers.get("Accept-Ranges"), "bytes")
            self.assertTrue((resp.headers.get("Content-Range") or "").startswith("bytes 0-1023/"))
            self.assertEqual(len(resp.read()), 1024)
        with urllib.request.urlopen(self._url("/static/reward-boat/stream-dusk.webp"), timeout=5) as resp:
            self.assertEqual(resp.status, 200)
            self.assertEqual(resp.headers.get("Content-Type"), "image/webp")

    def test_intro_route_media_and_win7_guards(self):
        import urllib.error
        import urllib.request

        class NoRedirect(urllib.request.HTTPRedirectHandler):
            def redirect_request(self, req, fp, code, msg, headers, newurl):
                return None

        opener = urllib.request.build_opener(NoRedirect)
        try:
            opener.open(self._url("/intro"), timeout=5)
            self.fail("expected 302 redirect from /intro")
        except urllib.error.HTTPError as err:
            self.assertEqual(err.code, 302)
            self.assertEqual(err.headers.get("Location"), "/intro/")

        with urllib.request.urlopen(self._url("/intro/"), timeout=5) as resp:
            self.assertEqual(resp.status, 200)
            html = resp.read().decode("utf-8")
            self.assertIn("通过反馈知效果", html)
            self.assertNotIn("autoplay", html.lower())
            self.assertNotIn("showModal", html)
            self.assertNotIn("inset:", html)
            self.assertNotIn("/teacher", html)
            self.assertIn('id="vidIntro1" muted', html)
            self.assertIn('class="clue-card" data-clue="0" role="button" tabindex="0"', html)
            for tag in ("G1", "G2", "G3", "K1", "K2", "D1", "D2"):
                self.assertNotIn(tag, html)

        # Verify reward-boat CSS has zero 8-digit hex colors and zero inset:
        root = Path(__file__).resolve().parents[1]
        boat_css = (root / "static" / "reward-boat" / "game.css").read_text(encoding="utf-8")
        import re as _re
        self.assertIsNone(_re.search(r"#[0-9a-fA-F]{8}\b", boat_css))
        self.assertNotIn("inset:", boat_css)

        req_vid = urllib.request.Request(
            self._url("/intro/assets/intro_alarm_mom.mp4"),
            headers={"Range": "bytes=0-1023"},
        )
        with urllib.request.urlopen(req_vid, timeout=5) as resp:
            self.assertEqual(resp.status, 206)
            self.assertEqual(resp.headers.get("Content-Type"), "video/mp4")
            self.assertEqual(len(resp.read()), 1024)

        with urllib.request.urlopen(self._url("/intro/assets/bg_campus.jpg"), timeout=5) as resp:
            self.assertEqual(resp.status, 200)
            self.assertEqual(resp.headers.get("Content-Type"), "image/jpeg")

        root = Path(__file__).resolve().parents[1]
        self.assertEqual(
            (root / "intro" / "intro.html").read_bytes(),
            (root / "intro" / "导入.html").read_bytes(),
        )

    def test_exam_close_and_reopen_unlocks_verified_students(self):
        _, login = self._req("POST", "/api/login", {"classId": "602", "guest": True, "displayName": "闭考测试"})
        token = login["token"]
        self._req("POST", "/api/teacher/exam-close", {"classId": "602", "closed": True})
        s1 = {
            "learnDone": True,
            "tableAnswers": {"blow": "touch_or_taste", "homework": "compare_answer"},
            "campusEventId": "CAMPUS-1",
            "campusProcessId": "try_adjust",
            "campusFeedbackId": "hand_temp",
        }
        s2 = {
            "learnDone": True,
            "q1": "check_clothes",
            "q2": "probe_food",
            "q3": "need_human",
            "q4Device": "temp_sensor",
            "q4Info": "temp_data",
        }
        s3 = {
            "diagramKind": "microwave",
            "input": "setpoint_temp",
            "output": "heat_or_not",
            "detect": True,
            "edgeBack": True,
            "compute": "compare_then_command",
            "replacedSetpoint": False,
            "twoProcesses": ["detect", "compare"],
            "learnDone": True,
        }
        self._req("POST", "/api/station", {"station": "station1", "payload": s1}, token=token)
        self._req("POST", "/api/station", {"station": "station2", "payload": s2}, token=token)
        _, s3_state = self._req("POST", "/api/station", {"station": "station3", "payload": s3}, token=token)
        self.assertFalse(s3_state["examUnlocked"])
        self._req("POST", "/api/teacher/exam-close", {"classId": "602", "closed": False})
        _, reopened = self._req("GET", "/api/state", token=token)
        self.assertTrue(reopened["examUnlocked"])
        self.assertFalse(reopened["examClosedByTeacher"])

        # Closing AFTER a student already unlocked exam MUST block /api/exam and /api/exam/submit
        import urllib.error
        self._req("POST", "/api/teacher/exam-close", {"classId": "602", "closed": True})
        _, closed_after = self._req("GET", "/api/state", token=token)
        self.assertTrue(closed_after["examClosedByTeacher"])
        self.assertFalse(closed_after["examUnlocked"])
        with self.assertRaises(urllib.error.HTTPError) as ctx_get:
            self._req("GET", "/api/exam?challenge=0", token=token)
        self.assertEqual(ctx_get.exception.code, 403)
        with self.assertRaises(urllib.error.HTTPError) as ctx_post:
            self._req("POST", "/api/exam/submit", {"responses": {}, "completed": True}, token=token)
        self.assertEqual(ctx_post.exception.code, 400)
        self._req("POST", "/api/teacher/exam-close", {"classId": "602", "closed": False})
        code_ok, _ = self._req("GET", "/api/exam?challenge=0", token=token)
        self.assertEqual(code_ok, 200)

    def test_concurrent_teacher_overview_and_logins(self):
        from concurrent.futures import ThreadPoolExecutor
        def worker(i: int):
            _, lg = self._req("POST", "/api/login", {"classId": "603", "guest": True, "displayName": f"并发{i}"})
            code, ov = self._req("GET", "/api/teacher")
            return code, len(ov["students"]), bool(lg.get("token"))
        with ThreadPoolExecutor(max_workers=10) as pool:
            results = list(pool.map(worker, range(20)))
        self.assertEqual(len(results), 20)
        for code, count, has_tok in results:
            self.assertEqual(code, 200)
            self.assertGreater(count, 0)
            self.assertTrue(has_tok)

    def test_teacher_l10_style_endpoints_and_reset_backup(self):
        _, lg = self._req("POST", "/api/login", {"classId": "601", "studentId": "test-601-01"})
        tok = lg["token"]
        self._req("POST", "/api/hint", {"station": "station1", "misses": 1}, token=tok)
        code, ov = self._req("GET", "/api/teacher/overview?class_id=601")
        self.assertEqual(code, 200)
        self.assertTrue(ov["ok"])
        self.assertEqual(ov["overview"]["denominator"], 51)
        self.assertGreaterEqual(ov["overview"]["logged_in"], 1)
        self.assertGreaterEqual(ov["overview"]["relic_uses"], 1)
        self.assertEqual(ov["overview"]["relic_by_station"]["s1"], 1)

        code, st = self._req("GET", "/api/teacher/students?class_id=601&support=assisted")
        self.assertEqual(code, 200)
        self.assertGreaterEqual(st["count"], 1)
        self.assertEqual(st["students"][0]["student_id"], "test-601-01")

        code, ans = self._req("GET", "/api/teacher/answers")
        self.assertEqual(code, 200)
        self.assertEqual(len(ans["items"]), 20)

        code, reset = self._req("POST", "/api/teacher/reset-students", {"student_ids": ["test-601-01"]})
        self.assertEqual(code, 200)
        self.assertTrue(reset["ok"])
        self.assertEqual(reset["reset_count"], 1)
        backup_file = Path(self.data_dir) / "backups" / reset["backup"]
        self.assertTrue(backup_file.is_file())

        _, st_after = self._req("GET", "/api/teacher/students?class_id=601&support=assisted")
        self.assertEqual(st_after["count"], 0)

    def test_gzip_etag_and_55_concurrent_clients(self):
        import urllib.error
        import urllib.request
        from concurrent.futures import ThreadPoolExecutor
        from server import warm_gzip

        warm_gzip()
        req = urllib.request.Request(self._url("/index.wasm"), headers={"Accept-Encoding": "gzip"})
        with urllib.request.urlopen(req, timeout=10) as resp:
            self.assertEqual(resp.status, 200)
            self.assertEqual(resp.headers.get("Content-Encoding"), "gzip")
            etag = resp.headers.get("ETag")
            self.assertTrue(etag)
            body = resp.read()
            # 37.68MB raw wasm should be ~9.65MB gzipped (< 15MB)
            self.assertLess(len(body), 15 * 1024 * 1024)

        req304 = urllib.request.Request(
            self._url("/index.wasm"),
            headers={"Accept-Encoding": "gzip", "If-None-Match": etag},
        )
        with self.assertRaises(urllib.error.HTTPError) as ctx:
            urllib.request.urlopen(req304, timeout=5)
        self.assertEqual(ctx.exception.code, 304)

        def client_open(_i: int):
            total_bytes = 0
            for path in ("/", "/index.js", "/index.wasm", "/api/config", "/api/roster?classId=601"):
                r = urllib.request.Request(self._url(path), headers={"Accept-Encoding": "gzip"})
                with urllib.request.urlopen(r, timeout=20) as resp:
                    if resp.status != 200:
                        return False, 0
                    total_bytes += len(resp.read())
            return True, total_bytes

        t0 = time.monotonic()
        with ThreadPoolExecutor(max_workers=55) as pool:
            results = list(pool.map(client_open, range(55)))
        elapsed = time.monotonic() - t0
        self.assertEqual(len(results), 55)
        for ok, nbytes in results:
            self.assertTrue(ok)
            self.assertGreater(nbytes, 5 * 1024 * 1024)
        sys.stderr.write(f"[55-client bench] 55 concurrent full opens finished in {elapsed:.2f}s\n")

    def test_formal_roster_counts_if_present(self):
        path = Path(__file__).resolve().parents[1] / "private" / "roster.json"
        if path.is_file():
            rows = load_formal(str(path))
            self.assertEqual(len(rows), 314)
            self.assertEqual(
                CLASS_COUNTS,
                {"601": 51, "602": 53, "603": 52, "604": 53, "605": 52, "606": 53},
            )


class AssetHashTests(unittest.TestCase):
    EXPECTED = {
        "locked/MB-01.png": "53dcf2e1e8ee4291638610f50e4a0370269ae054fdb796b602c5a5d9117c3b50",
        "locked/CHAR-player.png": "0e229a48f74d6ca2566ec1a08fe9932f5207f75558969af25b3076b99c50c057",
        "locked/S3-01.png": "9c82ca370b0ac6d9a2d5682ba4f2f2923c28f65510a4a0f47240606347afae88",
        "locked/I-01.png": "e17451f3fc051d0874a0e3872a1240ebb6138d428fde03ea201f22cfd631a916",
        "locked/I-02.png": "55daa5e51f2dee69b99e7c182f8dd0282f094a9badaa04e881af4f3532deeac7",
        "videos/FLOW-I_VID-INTRO-COMPARE.mp4": "6fceed78e9fc9b50b9e81fa7f8504ef8e43cc3781d3ec0edb6c0c088d0147504",
        "videos/FLOW-A_VID-HOOK-CAMPUS.mp4": "140459c9e95182261e8afd0e42b4c78eab7c127543f8b0fc3c24568af6ea7fba",
        "videos/FLOW-S2_VID-S2-HUMAN-FEEDBACK.mp4": "295f71afca560227aba9aaf211bf68470d9cec0ea391b9fbd1d74ef086ef504f",
        "videos/FLOW-S3-EDGE_VID-S3-FEEDBACK-EDGE.mp4": "03eac9eac2c015213181241f30d0f5eefe268bdd320ff8b2e018924b3edf190f",
        "videos/FLOW-S3-SIM_VID-S3-SIM-FEEDBACK.mp4": "7c248fc20e482e1fa076cb5a0ac09f9b6e0d81e4edcbf8072b60d379cd90eef1",
    }

    def test_sha256(self):
        import hashlib
        base = Path(__file__).resolve().parents[1] / "godot" / "assets"
        for rel, expect in self.EXPECTED.items():
            dig = hashlib.sha256((base / rel).read_bytes()).hexdigest()
            self.assertEqual(dig, expect, rel)


if __name__ == "__main__":
    unittest.main()
