"""Persisted student state. Isolated by DATA_DIR. Formal roster is never written here."""

from __future__ import annotations

import json
import os
import sqlite3
import threading
import uuid
from datetime import datetime
from zoneinfo import ZoneInfo

from scoring import HINT_QUOTA, summarize_attempts
from stations import STATION_ORDER, evaluate

TZ = ZoneInfo("Asia/Shanghai")
# 正式分母：601=51、602=53、603=52、604=53、605=52、606=53，合计 314
CLASS_COUNTS = {"601": 51, "602": 53, "603": 52, "604": 53, "605": 52, "606": 53}


def now() -> str:
    return datetime.now(TZ).isoformat(timespec="seconds")


def default_state() -> dict:
    stations = {
        sid: {"passed": False, "verified": False, "at": None, "evidence": {}, "payload": {}}
        for sid in STATION_ORDER
    }
    return {
        "stations": stations,
        "examUnlocked": False,
        "examClosedByTeacher": False,
        "attempts": [],
        "hintUsed": 0,
        "hintRemaining": HINT_QUOTA,
        "stars": None,
        # 奖励壳：待对齐；未锁前拒绝未对齐兑换
        "starRule": "pending_alignment_embed_detect_compare_feedback_PENDING_REVIEW",
        "redeemLog": [],
        "rewardEligible": False,
        "rewardProgress": {"gate": 0, "completed": False},
        "introSeen": False,
        "guest": False,
    }


class Store:
    def __init__(self, data_dir: str, roster: list[dict], test_mode: bool = True):
        self.data_dir = data_dir
        os.makedirs(data_dir, exist_ok=True)
        self.roster = tuple(dict(r) for r in roster)
        self.test_mode = test_mode
        self._lock = threading.RLock()
        self._db = os.path.join(data_dir, "g6l11.sqlite3")
        self._init()

    def _conn(self):
        conn = sqlite3.connect(self._db, timeout=30.0, check_same_thread=False)
        conn.row_factory = sqlite3.Row
        conn.execute("PRAGMA busy_timeout=10000")
        return conn

    def _init(self):
        with self._lock:
            conn = self._conn()
            try:
                conn.execute("PRAGMA journal_mode=WAL")
                conn.execute("PRAGMA synchronous=NORMAL")
                conn.executescript(
                    """
                    CREATE TABLE IF NOT EXISTS states (
                        id TEXT PRIMARY KEY,
                        body TEXT NOT NULL
                    );
                    CREATE TABLE IF NOT EXISTS sessions (
                        token TEXT PRIMARY KEY,
                        student_id TEXT NOT NULL,
                        at TEXT NOT NULL
                    );
                    CREATE TABLE IF NOT EXISTS events (
                        seq INTEGER PRIMARY KEY AUTOINCREMENT,
                        student_id TEXT NOT NULL,
                        kind TEXT NOT NULL,
                        body TEXT NOT NULL,
                        at TEXT NOT NULL
                    );
                    """
                )
                conn.commit()
            finally:
                conn.close()

    def find_student(self, student_id: str) -> dict | None:
        for r in self.roster:
            if r["id"] == student_id:
                return dict(r)
        return None

    def students_in_class(self, class_id: str) -> list[dict]:
        return [dict(r) for r in self.roster if r["classId"] == class_id]

    def login(self, class_id: str, student_id: str | None = None, display_name: str | None = None, guest: bool = False) -> dict:
        with self._lock:
            if class_id not in CLASS_COUNTS:
                raise ValueError("unknown class")
            if guest:
                if not display_name or not str(display_name).strip():
                    raise ValueError("guest needs a name")
                name = str(display_name).strip()[:16]
                student_id = f"guest-{class_id}-{uuid.uuid4().hex[:10]}"
                identity = {"id": student_id, "classId": class_id, "name": name, "guest": True}
            else:
                identity = self.find_student(student_id or "")
                if not identity or identity["classId"] != class_id:
                    raise ValueError("unknown student")
            state = self.load(identity["id"])
            if identity.get("guest"):
                state["guest"] = True
                state["displayName"] = identity["name"]
                self._save(identity["id"], state)
            token = uuid.uuid4().hex
            conn = self._conn()
            try:
                conn.execute(
                    "INSERT INTO sessions(token,student_id,at) VALUES(?,?,?)",
                    (token, identity["id"], now()),
                )
                conn.commit()
            finally:
                conn.close()
            return {
                "token": token,
                "student": {
                    "id": identity["id"],
                    "classId": class_id,
                    "displayName": identity.get("name"),
                    "guest": bool(identity.get("guest")),
                },
                "state": self.public_state(identity["id"]),
            }

    def auth(self, token: str) -> str:
        if not token:
            raise ValueError("missing token")
        conn = self._conn()
        try:
            row = conn.execute("SELECT student_id FROM sessions WHERE token=?", (token,)).fetchone()
        finally:
            conn.close()
        if not row:
            raise ValueError("invalid token")
        return row["student_id"]

    def logout(self, token: str) -> None:
        conn = self._conn()
        try:
            conn.execute("DELETE FROM sessions WHERE token=?", (token,))
            conn.commit()
        finally:
            conn.close()

    def load(self, student_id: str) -> dict:
        conn = self._conn()
        try:
            row = conn.execute("SELECT body FROM states WHERE id=?", (student_id,)).fetchone()
        finally:
            conn.close()
        if not row:
            return default_state()
        body = json.loads(row["body"])
        base = default_state()
        base.update(body)
        for sid in STATION_ORDER:
            slot = dict(default_state()["stations"][sid])
            slot.update(base.get("stations", {}).get(sid) or {})
            base.setdefault("stations", {})[sid] = slot
        return base

    def _save(self, student_id: str, state: dict) -> None:
        conn = self._conn()
        try:
            conn.execute(
                "INSERT INTO states(id,body) VALUES(?,?) ON CONFLICT(id) DO UPDATE SET body=excluded.body",
                (student_id, json.dumps(state, ensure_ascii=False)),
            )
            conn.commit()
        finally:
            conn.close()

    def _log(self, student_id: str, kind: str, body: dict) -> None:
        conn = self._conn()
        try:
            conn.execute(
                "INSERT INTO events(student_id,kind,body,at) VALUES(?,?,?,?)",
                (student_id, kind, json.dumps(body, ensure_ascii=False), now()),
            )
            conn.commit()
        finally:
            conn.close()

    def _merge_state(self, raw_body: str | None) -> dict:
        if not raw_body:
            return default_state()
        body = json.loads(raw_body)
        base = default_state()
        base.update(body)
        for sid in STATION_ORDER:
            slot = dict(default_state()["stations"][sid])
            slot.update(base.get("stations", {}).get(sid) or {})
            base.setdefault("stations", {})[sid] = slot
        return base

    def _public_from_state(self, student_id: str, state: dict, identity: dict | None = None) -> dict:
        summary = summarize_attempts(
            state.get("attempts") or [],
            historical_reward=state.get("rewardEligible", False),
        )
        state["rewardEligible"] = summary["rewardEligible"]
        if identity is None:
            identity = self.find_student(student_id)
        display = (identity or {}).get("name") or state.get("displayName")
        class_id = (identity or {}).get("classId") or (
            student_id.split("-")[1] if student_id.startswith("guest-") else None
        )
        return {
            "studentId": student_id,
            "classId": class_id,
            "displayName": display,
            "guest": bool((identity or {}).get("guest") or state.get("guest")),
            "stations": {
                sid: {
                    "passed": s["passed"],
                    "verified": s["verified"],
                    "at": s["at"],
                    "evidence": s.get("evidence") or {},
                }
                for sid, s in state["stations"].items()
            },
            "examUnlocked": state["examUnlocked"],
            "examClosedByTeacher": state["examClosedByTeacher"],
            "hintUsed": state["hintUsed"],
            "hintRemaining": state["hintRemaining"],
            "stars": state["stars"],
            "starRule": state["starRule"],
            "redeemLog": state["redeemLog"],
            "rewardEligible": summary["rewardEligible"],
            "rewardProgress": state["rewardProgress"],
            "introSeen": state["introSeen"],
            "baseCorrect": summary["baseCorrect"],
            "challengeCorrect": summary["challengeCorrect"],
            "knowledgePassed": summary["knowledgePassed"],
            "mastery": None,
            "first": summary["first"],
            "latest": summary["latest"],
            "absent": summary["absent"],
            "knowledgeLine": summary["knowledgeLine"],
            "rewardLine": summary["rewardLine"],
        }

    def public_state(self, student_id: str) -> dict:
        state = self.load(student_id)
        return self._public_from_state(student_id, state)

    def mark_intro(self, student_id: str) -> dict:
        with self._lock:
            state = self.load(student_id)
            state["introSeen"] = True
            self._save(student_id, state)
            self._log(student_id, "intro", {"seen": True})
            return self.public_state(student_id)

    def submit_station(self, student_id: str, station: str, payload: dict) -> dict:
        if station not in STATION_ORDER:
            raise ValueError("unknown station")
        with self._lock:
            state = self.load(student_id)
            idx = STATION_ORDER.index(station)
            for prev in STATION_ORDER[:idx]:
                if not state["stations"][prev]["passed"] or not state["stations"][prev]["verified"]:
                    raise ValueError("previous station not verified")
            result = evaluate(station, payload)
            slot = state["stations"][station]
            slot["payload"] = payload
            slot["evidence"] = result["evidence"]
            slot["passed"] = result["passed"]
            slot["verified"] = result["passed"]
            slot["at"] = now() if result["passed"] else slot.get("at")
            if all(state["stations"][s]["passed"] and state["stations"][s]["verified"] for s in STATION_ORDER):
                if not state["examClosedByTeacher"]:
                    state["examUnlocked"] = True
            self._save(student_id, state)
            self._log(student_id, "station", {"station": station, "passed": result["passed"], "evidence": result["evidence"]})
            return self.public_state(student_id)

    def reset_station(self, student_id: str, station: str) -> dict:
        if station not in STATION_ORDER:
            raise ValueError("unknown station")
        with self._lock:
            state = self.load(student_id)
            state["stations"][station] = default_state()["stations"][station]
            self._save(student_id, state)
            self._log(student_id, "station-reset", {"station": station})
            return self.public_state(student_id)

    def use_hint(self, student_id: str, station: str, misses: int = 1) -> dict:
        with self._lock:
            state = self.load(student_id)
            if state["hintRemaining"] <= 0:
                return {"ok": False, "reason": "quota", "hintRemaining": 0, "hintUsed": state["hintUsed"]}
            state["hintRemaining"] -= 1
            state["hintUsed"] += 1
            verify_state = self._hint_verify_state(state, station)
            from stations import hint_text
            text = hint_text(station, misses, verify_state)
            self._save(student_id, state)
            self._log(student_id, "hint", {"station": station, "remaining": state["hintRemaining"], "verifyState": verify_state})
            return {
                "ok": True,
                "text": text,
                "hintRemaining": state["hintRemaining"],
                "hintUsed": state["hintUsed"],
                "verifyState": verify_state,
            }

    def _hint_verify_state(self, state: dict, station: str) -> str:
        if station in STATION_ORDER:
            idx = STATION_ORDER.index(station)
            for prev in STATION_ORDER[:idx]:
                if not state["stations"][prev]["passed"]:
                    return "locked"
                if not state["stations"][prev]["verified"]:
                    return "done_unverified"
            if state["stations"][station]["passed"] and not state["stations"][station]["verified"]:
                return "done_unverified"
        if station == "exam" and not state["examUnlocked"]:
            return "locked"
        return "unlocked"

    def submit_exam(self, student_id: str, responses: dict, completed: bool = True) -> dict:
        import bank
        with self._lock:
            state = self.load(student_id)
            if not state["examUnlocked"]:
                raise ValueError("exam locked")
            if state["examClosedByTeacher"]:
                raise ValueError("exam closed")
            graded = bank.grade_paper(responses)
            paper = {
                "completed": completed,
                "baseCorrect": graded["baseCorrect"] if completed else None,
                "challengeCorrect": graded["challengeCorrect"] if completed else None,
                "unanswered": graded["unanswered"],
                "byItem": graded["byItem"] if completed else None,
                "perGoalOk": graded.get("perGoalOk") if completed else None,
                "at": now(),
            }
            if completed:
                state["attempts"].append(paper)
            summary = summarize_attempts(state["attempts"], historical_reward=state.get("rewardEligible", False))
            state["rewardEligible"] = summary["rewardEligible"]
            self._save(student_id, state)
            self._log(
                student_id,
                "exam",
                {
                    "completed": completed,
                    "baseCorrect": paper["baseCorrect"],
                    "challengeCorrect": paper["challengeCorrect"],
                    "perGoalOk": paper.get("perGoalOk"),
                },
            )
            public = self.public_state(student_id)
            public["examResult"] = {
                "baseCorrect": paper["baseCorrect"],
                "challengeCorrect": paper["challengeCorrect"],
                "knowledgePassed": summary["knowledgePassed"],
                "rewardEligible": summary["rewardEligible"],
                "mastery": None,
                "completed": completed,
                "reviewStatus": "draft_pending_independent_review",
            }
            return public

    def update_reward(self, student_id: str, progress: dict) -> dict:
        with self._lock:
            state = self.load(student_id)
            summary = summarize_attempts(state.get("attempts") or [], historical_reward=state.get("rewardEligible", False))
            if not summary["rewardEligible"]:
                raise ValueError("reward locked")
            # 奖励壳未对齐：只记录意愿，不开放未对齐玩法
            state["rewardProgress"] = {
                "gate": int(progress.get("gate") or 0),
                "completed": False,
                "pendingAlignment": True,
                "at": now(),
            }
            self._save(student_id, state)
            self._log(student_id, "reward", state["rewardProgress"])
            return self.public_state(student_id)

    def redeem(self, student_id: str, item_id: str) -> dict:
        return {
            "ok": False,
            "reason": "pending_alignment_embed_detect_compare_feedback",
            "message": "奖励壳须内嵌本课「检测—比较—回边」，未对齐前暂不能兑换。（推荐／待审，非已批准）",
            "itemId": item_id,
        }

    def set_class_exam(self, class_id: str, closed: bool) -> None:
        with self._lock:
            conn = self._conn()
            try:
                raw_rows = conn.execute("SELECT id, body FROM states").fetchall()
                existing = {row["id"]: self._merge_state(row["body"]) for row in raw_rows}
                target_ids = {r["id"] for r in self.students_in_class(class_id)}
                for sid in list(existing.keys()):
                    if sid.startswith(f"guest-{class_id}-"):
                        target_ids.add(sid)
                updates = []
                for sid in target_ids:
                    state = existing.get(sid) or default_state()
                    state["examClosedByTeacher"] = closed
                    if not closed and all(
                        state["stations"][s]["passed"] and state["stations"][s]["verified"]
                        for s in STATION_ORDER
                    ):
                        state["examUnlocked"] = True
                    updates.append((sid, json.dumps(state, ensure_ascii=False)))
                conn.executemany(
                    "INSERT INTO states(id,body) VALUES(?,?) ON CONFLICT(id) DO UPDATE SET body=excluded.body",
                    updates,
                )
                conn.commit()
            finally:
                conn.close()

    def overview(self) -> list[dict]:
        rows = []
        seen = set()
        conn = self._conn()
        try:
            raw_rows = conn.execute("SELECT id, body FROM states").fetchall()
        finally:
            conn.close()
        state_map = {row["id"]: self._merge_state(row["body"]) for row in raw_rows}
        for r in self.roster:
            seen.add(r["id"])
            st = state_map.get(r["id"]) or default_state()
            pub = self._public_from_state(r["id"], st, identity=r)
            rows.append(self._overview_row(r["classId"], r["name"], pub, guest=False))
        for sid, st in state_map.items():
            if sid in seen:
                continue
            pub = self._public_from_state(sid, st)
            rows.append(self._overview_row(pub.get("classId"), pub.get("displayName"), pub, guest=True))
        return rows

    def _overview_row(self, class_id, name, pub, guest: bool) -> dict:
        latest = pub.get("latest")
        return {
            "classId": class_id,
            "studentId": pub["studentId"],
            "displayName": name,
            "guest": guest,
            "stations": {sid: pub["stations"][sid]["passed"] for sid in STATION_ORDER},
            "stationsVerified": {sid: pub["stations"][sid]["verified"] for sid in STATION_ORDER},
            "examUnlocked": pub["examUnlocked"],
            "baseCorrect": pub["baseCorrect"],
            "challengeCorrect": pub["challengeCorrect"],
            "knowledgePassed": pub["knowledgePassed"],
            "rewardEligible": pub["rewardEligible"],
            "mastery": None,
            "hintUsed": pub["hintUsed"],
            "hintRemaining": pub["hintRemaining"],
            "absent": pub["absent"],
            "latestAt": (latest or {}).get("at"),
        }
