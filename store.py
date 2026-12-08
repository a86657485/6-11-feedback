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
        "loggedIn": False,
        "lastActiveAt": None,
        "hintByStation": {},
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
                    CREATE TABLE IF NOT EXISTS settings (
                        key TEXT PRIMARY KEY,
                        body TEXT NOT NULL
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
                if not self.test_mode:
                    raise ValueError("guest login disabled in formal mode")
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
            ts = now()
            state["loggedIn"] = True
            state["lastActiveAt"] = ts
            if class_id in self._exam_closed_set():
                state["examClosedByTeacher"] = True
            if identity.get("guest"):
                state["guest"] = True
                state["displayName"] = identity["name"]
            self._save(identity["id"], state)
            token = uuid.uuid4().hex
            conn = self._conn()
            try:
                conn.execute(
                    "INSERT INTO sessions(token,student_id,at) VALUES(?,?,?)",
                    (token, identity["id"], ts),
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
        closed_set = self._exam_closed_set()
        effective_closed = bool(state.get("examClosedByTeacher")) or (bool(class_id) and class_id in closed_set)
        effective_unlocked = bool(state.get("examUnlocked")) and not effective_closed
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
            "examUnlocked": effective_unlocked,
            "examClosedByTeacher": effective_closed,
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
            state["loggedIn"] = True
            state["lastActiveAt"] = now()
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
            ts = now()
            state["loggedIn"] = True
            state["lastActiveAt"] = ts
            slot = state["stations"][station]
            slot["payload"] = payload
            slot["evidence"] = result["evidence"]
            slot["passed"] = result["passed"]
            slot["verified"] = result["passed"]
            slot["at"] = ts if result["passed"] else slot.get("at")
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
            state["loggedIn"] = True
            state["lastActiveAt"] = now()
            hbs = dict(state.get("hintByStation") or {})
            hbs[station] = int(hbs.get(station) or 0) + 1
            state["hintByStation"] = hbs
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
            identity = self.find_student(student_id)
            class_id = (identity or {}).get("classId") or (
                student_id.split("-")[1] if student_id.startswith("guest-") else None
            )
            effective_closed = bool(state.get("examClosedByTeacher")) or (
                bool(class_id) and class_id in self._exam_closed_set()
            )
            if effective_closed:
                raise ValueError("exam closed")
            if not state["examUnlocked"]:
                raise ValueError("exam locked")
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
            state["loggedIn"] = True
            state["lastActiveAt"] = paper["at"]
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
            ch_answered = any(graded["byItem"].get(qid) is not None for qid in bank.CHALLENGE_IDS)
            wrong_items = bank.review_wrong_items(graded["byItem"], include_challenge=ch_answered) if completed else []
            public["examResult"] = {
                "baseCorrect": paper["baseCorrect"],
                "baseTotal": len(bank.BASE_IDS),
                "challengeCorrect": paper["challengeCorrect"],
                "challengeTotal": len(bank.CHALLENGE_IDS),
                "challengeAnswered": ch_answered,
                "perGoalOk": paper.get("perGoalOk"),
                "knowledgePassed": summary["knowledgePassed"],
                "rewardEligible": summary["rewardEligible"],
                "mastery": None,
                "completed": completed,
                "wrongItems": wrong_items,
                "reviewStatus": "draft_pending_independent_review",
            }
            return public

    def update_reward(self, student_id: str, progress: dict) -> dict:
        with self._lock:
            state = self.load(student_id)
            # 2026-12-08 按老师要求：玩过小游戏就上榜，不再要求三站+考核达标才允许上报
            # （兑换闸门不在此处，仍由 redeem() 一律拒绝）
            prev = state.get("rewardProgress") or {}
            total_levels = max(1, int(progress.get("totalLevels") or prev.get("totalLevels") or 10))
            prev_max = int(prev.get("maxClearedLevel") or 0)
            cur_max = max(prev_max, int(progress.get("maxClearedLevel") or 0))
            completed = bool(prev.get("completed")) or bool(progress.get("completed")) or (cur_max >= total_levels)
            state["rewardProgress"] = {
                "level": int(progress.get("level") or prev.get("level") or 1),
                "totalLevels": total_levels,
                "maxClearedLevel": cur_max,
                "starsTotal": max(int(prev.get("starsTotal") or 0), int(progress.get("starsTotal") or 0)),
                "gate": int(progress.get("gate") or 0),
                "score": int(progress.get("score") or 0),
                "totalLights": max(int(prev.get("totalLights") or 0), int(progress.get("totalLights") or 0)),
                "quizScore": max(int(prev.get("quizScore") or 0), int(progress.get("quizScore") or 0)),
                "quizCompleted": bool(prev.get("quizCompleted")) or bool(progress.get("quizCompleted")),
                "reefHits": max(int(prev.get("reefHits") or 0), int(progress.get("reefHits") or 0)),
                "rescueAnswered": max(int(prev.get("rescueAnswered") or 0), int(progress.get("rescueAnswered") or 0)),
                "completed": completed,
                "at": now(),
            }
            self._save(student_id, state)
            self._log(student_id, "reward", state["rewardProgress"])
            return self.public_state(student_id)

    def reward_leaderboard(self, class_id: str | None = None, limit: int = 10) -> dict:
        """纸船闯关榜：通关关数优先、累计灯数次之。只统计真正玩过的学生。

        仅展示，不改动兑换闸门（奖励仍为 PENDING_REVIEW，兑换一律拒绝）。
        """
        with self._lock:
            conn = self._conn()
            try:
                rows = conn.execute("SELECT id, body FROM states").fetchall()
            finally:
                conn.close()
            roster = {s["id"]: s for s in self.roster}
            played: list[dict] = []
            for row in rows:
                info = roster.get(row["id"])
                if info is None:
                    continue  # 游客与已移出名单的记录不进榜
                if class_id and info["classId"] != class_id:
                    continue
                try:
                    body = json.loads(row["body"])
                except (TypeError, ValueError):
                    continue
                prog = body.get("rewardProgress") or {}
                lights = int(prog.get("totalLights") or 0)
                cleared = int(prog.get("maxClearedLevel") or 0)
                if lights <= 0 and cleared <= 0:
                    continue
                total_levels = max(1, int(prog.get("totalLevels") or 10))
                played.append(
                    {
                        "student_id": info["id"],
                        "display_name": info["name"],
                        "class_id": info["classId"],
                        "total_levels": total_levels,
                        "total_lights": lights,
                        "max_cleared_level": min(cleared, total_levels),
                        "quiz_score": int(prog.get("quizScore") or 0),
                        "completed": bool(prog.get("completed")) or cleared >= total_levels,
                        "at": prog.get("at"),
                    }
                )
            # 走得远优先（防在前几关反复刷灯），同关数再比累计灯数与学习积分
            played.sort(
                key=lambda r: (
                    -r["max_cleared_level"],
                    -r["total_lights"],
                    -r["quiz_score"],
                    str(r["at"] or ""),
                    r["display_name"],
                )
            )
            for i, rec in enumerate(played):
                rec["rank"] = i + 1
            limit = max(1, min(int(limit or 10), 50))
            return {
                "scope": class_id or "grade",
                "class_id": class_id,
                "participants": len(played),
                "completed": sum(1 for r in played if r["completed"]),
                "best_lights": max((r["total_lights"] for r in played), default=0),
                "rows": played[:limit],
                "at": now(),
            }

    def redeem(self, student_id: str, item_id: str) -> dict:
        return {
            "ok": False,
            "reason": "pending_alignment_embed_detect_compare_feedback",
            "message": "奖励壳须内嵌本课「检测—比较—回边」，未对齐前暂不能兑换。（推荐／待审，非已批准）",
            "itemId": item_id,
        }

    def _exam_closed_set(self) -> set[str]:
        conn = self._conn()
        try:
            row = conn.execute("SELECT body FROM settings WHERE key='exam_closed'").fetchone()
        finally:
            conn.close()
        if not row:
            return set()
        try:
            data = json.loads(row["body"])
            return set(data) if isinstance(data, list) else set()
        except Exception:
            return set()

    def _save_exam_closed_set(self, closed_set: set[str]) -> None:
        conn = self._conn()
        try:
            conn.execute(
                "INSERT INTO settings(key,body) VALUES('exam_closed',?) ON CONFLICT(key) DO UPDATE SET body=excluded.body",
                (json.dumps(sorted(closed_set), ensure_ascii=False),),
            )
            conn.commit()
        finally:
            conn.close()

    def set_class_exam(self, class_id: str, closed: bool) -> None:
        with self._lock:
            closed_set = self._exam_closed_set()
            if closed:
                closed_set.add(class_id)
            else:
                closed_set.discard(class_id)
            self._save_exam_closed_set(closed_set)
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
                    if closed:
                        state["examUnlocked"] = False
                    elif all(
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

    def reset_students(self, student_ids: list[str]) -> dict:
        ids = [str(s).strip() for s in student_ids if str(s).strip()]
        if not ids:
            raise ValueError("student_ids is required")
        with self._lock:
            conn = self._conn()
            snapshot: dict[str, dict] = {}
            try:
                for sid in ids:
                    row = conn.execute("SELECT body FROM states WHERE id=?", (sid,)).fetchone()
                    if row:
                        snapshot[sid] = json.loads(row["body"])
                backup_dir = os.path.join(self.data_dir, "backups")
                os.makedirs(backup_dir, exist_ok=True)
                stamp = datetime.now(TZ).strftime("%Y%m%d_%H%M%S")
                backup_path = os.path.join(backup_dir, f"reset_{stamp}_{uuid.uuid4().hex[:6]}.json")
                with open(backup_path, "w", encoding="utf-8") as f:
                    json.dump({"at": now(), "student_ids": ids, "states": snapshot}, f, ensure_ascii=False, indent=2)
                for sid in ids:
                    conn.execute("DELETE FROM states WHERE id=?", (sid,))
                    conn.execute("DELETE FROM sessions WHERE student_id=?", (sid,))
                conn.commit()
            finally:
                conn.close()
            for sid in ids:
                self._log(sid, "teacher-reset", {"backup": os.path.basename(backup_path)})
            return {"ok": True, "reset_count": len(ids), "backup": os.path.basename(backup_path)}

    def _goal_scores_from_attempt(self, attempt: dict) -> dict:
        import bank
        by_item = attempt.get("byItem") or {}
        goal_scores: dict[str, dict] = {}
        for g in ("G1", "G2", "G3"):
            item_ids = [q["id"] for q in bank.BANK if q["tier"] == "base" and g in q.get("goalTags", [])]
            correct = sum(1 for qid in item_ids if by_item.get(qid) is True)
            total = len(item_ids)
            goal_scores[g] = {
                "correct": correct,
                "total": total,
                "half_passed": correct * 2 >= total if total else True,
            }
        return goal_scores

    def _teacher_student_row(self, student_id: str, class_id: str, name: str, st: dict, guest: bool = False) -> dict:
        from scoring import BASE_TOTAL, CHALLENGE_TOTAL, knowledge_passed, reward_from_paper
        completed = [a for a in (st.get("attempts") or []) if a.get("completed")]
        first_att = completed[0] if completed else None
        recent_att = completed[-1] if completed else None

        def build_base(att: dict | None) -> dict | None:
            if not att:
                return None
            gscores = self._goal_scores_from_attempt(att)
            per_ok = att.get("perGoalOk")
            if per_ok is None:
                per_ok = all(v["half_passed"] for v in gscores.values())
            sc = int(att.get("baseCorrect") or 0)
            return {
                "score": sc,
                "total": BASE_TOTAL,
                "base_passed": knowledge_passed(sc, per_ok),
                "goal_scores": gscores,
                "at": att.get("at"),
            }

        def build_challenge(att: dict | None) -> dict | None:
            if not att:
                return None
            by_item = att.get("byItem") or {}
            ch_answered = any(by_item.get(k) is not None for k in by_item if "-c" in k)
            if not ch_answered and not att.get("challengeCorrect"):
                return None
            sc = int(att.get("challengeCorrect") or 0)
            return {
                "score": sc,
                "total": CHALLENGE_TOTAL,
                "challenge_passed": sc >= 3,
            }

        s_map = st.get("stations") or {}
        s1_ok = bool((s_map.get("station1") or {}).get("verified"))
        s2_ok = bool((s_map.get("station2") or {}).get("verified"))
        s3_ok = bool((s_map.get("station3") or {}).get("verified"))
        relics_used = int(st.get("hintUsed") or 0)
        logged_in = bool(
            st.get("loggedIn")
            or st.get("introSeen")
            or s1_ok
            or s2_ok
            or s3_ok
            or completed
            or relics_used > 0
        )
        last_active = st.get("lastActiveAt")
        if not last_active:
            times = [t for t in [
                (recent_att or {}).get("at"),
                (s_map.get("station3") or {}).get("at"),
                (s_map.get("station2") or {}).get("at"),
                (s_map.get("station1") or {}).get("at"),
            ] if t]
            last_active = max(times) if times else None

        first_base = build_base(first_att)
        recent_base = build_base(recent_att)
        first_challenge = build_challenge(recent_att or first_att)
        reward_unlocked = bool(st.get("rewardEligible")) or any(
            reward_from_paper(a.get("baseCorrect")) for a in completed
        )
        rp = st.get("rewardProgress") or {}
        s1_ev = (s_map.get("station1") or {}).get("evidence") or {}
        s2_ev = (s_map.get("station2") or {}).get("evidence") or {}
        s3_ev = (s_map.get("station3") or {}).get("evidence") or {}
        return {
            "student_id": student_id,
            "class_id": class_id,
            "display_name": name,
            "guest": guest,
            "logged_in": logged_in,
            "last_active_at": last_active,
            "evidence": {
                "stations": {"s1": s1_ok, "s2": s2_ok, "s3": s3_ok},
                "relics_used": relics_used,
            },
            "station_details": {
                "s1": s1_ev,
                "s2": s2_ev,
                "s3": s3_ev,
            },
            "first_base": first_base,
            "recent_base": recent_base,
            "first_challenge": first_challenge,
            "assisted": relics_used > 0,
            "reward_unlocked": reward_unlocked,
            "reward_levels_cleared": int(rp.get("gate") or 0),
            "sync_state": "synced",
            "hint_by_station": st.get("hintByStation") or {},
            "_first_attempt": first_att,
        }

    def _all_teacher_rows(self, class_id: str = "") -> list[dict]:
        conn = self._conn()
        try:
            raw_rows = conn.execute("SELECT id, body FROM states").fetchall()
        finally:
            conn.close()
        state_map = {row["id"]: self._merge_state(row["body"]) for row in raw_rows}
        rows: list[dict] = []
        seen: set[str] = set()
        for r in self.roster:
            if class_id and r["classId"] != class_id:
                continue
            seen.add(r["id"])
            st = state_map.get(r["id"]) or default_state()
            rows.append(self._teacher_student_row(r["id"], r["classId"], r["name"], st, guest=False))
        for sid, st in state_map.items():
            if sid in seen:
                continue
            cid = sid.split("-")[1] if sid.startswith("guest-") and len(sid.split("-")) > 1 else ""
            if class_id and cid != class_id:
                continue
            rows.append(self._teacher_student_row(sid, cid, st.get("displayName") or sid, st, guest=True))
        return rows

    def teacher_overview(self, class_id: str = "") -> dict:
        import bank
        cid = class_id if class_id in CLASS_COUNTS else ""
        rows = self._all_teacher_rows(cid)
        # 正式指标分母固定为官方班级分母；过滤访客测试号以免污染班级真实统计
        official = [r for r in rows if not r["guest"]]
        denom = CLASS_COUNTS[cid] if cid else sum(CLASS_COUNTS.values())
        logged_in = sum(1 for r in official if r["logged_in"])
        s1_cnt = sum(1 for r in official if r["evidence"]["stations"]["s1"])
        s2_cnt = sum(1 for r in official if r["evidence"]["stations"]["s2"])
        s3_cnt = sum(1 for r in official if r["evidence"]["stations"]["s3"])
        tested_rows = [r for r in official if r["first_base"] is not None]
        tested = len(tested_rows)
        first_passed = sum(1 for r in tested_rows if r["first_base"]["base_passed"])
        avg_first = round(sum(r["first_base"]["score"] for r in tested_rows) / tested, 1) if tested else None
        recent_rows = [r for r in official if r["recent_base"] is not None]
        avg_recent = round(sum(r["recent_base"]["score"] for r in recent_rows) / len(recent_rows), 1) if recent_rows else None
        relic_uses = sum(r["evidence"]["relics_used"] for r in official)
        assisted_count = sum(1 for r in official if r["assisted"])
        relic_avg = round(relic_uses / logged_in, 2) if logged_in else 0
        rbs = {"hub": 0, "s1": 0, "s2": 0, "s3": 0, "exam": 0}
        for r in official:
            for k, v in (r.get("hint_by_station") or {}).items():
                if k == "station1":
                    rbs["s1"] += int(v)
                elif k == "station2":
                    rbs["s2"] += int(v)
                elif k == "station3":
                    rbs["s3"] += int(v)
                elif k == "exam":
                    rbs["exam"] += int(v)
                else:
                    rbs["hub"] += int(v)

        goals_out: dict[str, dict] = {}
        for g in ("G1", "G2", "G3"):
            hp = sum(1 for r in tested_rows if r["first_base"]["goal_scores"][g]["half_passed"])
            goals_out[g] = {
                "half_passed": hp,
                "tested": tested,
                "half_pass_rate": round(hp * 1000 / tested) / 10 if tested else 0,
            }

        kd_coverage: dict[str, dict] = {}
        for tag in ("K1", "D1"):
            item_ids = [q["id"] for q in bank.BANK if q["tier"] == "base" and tag in q.get("goalTags", [])]
            total_ans = len(item_ids) * tested
            correct_ans = 0
            for r in tested_rows:
                bi = (r.get("_first_attempt") or {}).get("byItem") or {}
                correct_ans += sum(1 for qid in item_ids if bi.get(qid) is True)
            kd_coverage[tag] = {"correct": correct_ans, "total": total_ans}

        wrong_counts: dict[str, int] = {}
        misc_counts: dict[str, int] = {}
        misc_explain: dict[str, str] = {}
        item_map = {q["id"]: q for q in bank.BANK}
        for r in tested_rows:
            bi = (r.get("_first_attempt") or {}).get("byItem") or {}
            for qid, ok in bi.items():
                if ok is False:
                    wrong_counts[qid] = wrong_counts.get(qid, 0) + 1
                    item = item_map.get(qid)
                    if item and item.get("misconception"):
                        mid = str(item["misconception"])
                        misc_counts[mid] = misc_counts.get(mid, 0) + 1
                        if mid not in misc_explain:
                            misc_explain[mid] = str(item.get("explain") or "")
        high_freq_wrong = [
            {
                "id": item_map[qid].get("code") or qid,
                "qid": qid,
                "prompt": item_map[qid].get("prompt") or "",
                "count": cnt,
            }
            for qid, cnt in sorted(wrong_counts.items(), key=lambda kv: (-kv[1], kv[0]))[:5]
            if qid in item_map
        ]
        top_misconceptions = [
            {
                "misconception_id": mid,
                "count": cnt,
                "sample_explain": misc_explain.get(mid, ""),
            }
            for mid, cnt in sorted(misc_counts.items(), key=lambda kv: (-kv[1], kv[0]))[:5]
        ]

        return {
            "classes": sorted(CLASS_COUNTS.keys()),
            "class_id": cid or "all",
            "denominator": denom,
            "logged_in": logged_in,
            "stations": {"s1": s1_cnt, "s2": s2_cnt, "s3": s3_cnt},
            "tested": tested,
            "first_passed": first_passed,
            "average_first_score": avg_first,
            "average_recent_score": avg_recent,
            "relic_uses": relic_uses,
            "relic_avg": relic_avg,
            "assisted_count": assisted_count,
            "relic_by_station": rbs,
            "goals": goals_out,
            "kd_coverage": kd_coverage,
            "high_freq_wrong": high_freq_wrong,
            "top_misconceptions": top_misconceptions,
            "reward_played": sum(1 for r in official if r["reward_levels_cleared"] > 0),
            "reward_all_cleared": sum(1 for r in official if r["reward_levels_cleared"] >= 7),
            "reward_total_levels": 7,
            "exam_closed": sorted(self._exam_closed_set()),
            "updated_at": now(),
        }

    def teacher_students(
        self,
        class_id: str = "",
        name: str = "",
        goal: str = "",
        evidence: str = "all",
        support: str = "all",
        status: str = "all",
        band: str = "all",
    ) -> dict:
        cid = class_id if class_id in CLASS_COUNTS else ""
        rows = self._all_teacher_rows(cid)
        q_name = name.strip().lower()
        out = []
        for r in rows:
            if q_name:
                hay = f"{r['display_name']} {r['student_id']}".lower()
                if q_name not in hay:
                    continue
            st = r["evidence"]["stations"]
            st_cnt = int(bool(st["s1"])) + int(bool(st["s2"])) + int(bool(st["s3"]))
            if evidence == "complete" and st_cnt != 3:
                continue
            if evidence == "incomplete" and not (0 < st_cnt < 3):
                continue
            if evidence == "missing" and (r["logged_in"] or st_cnt > 0):
                continue
            if support == "independent" and (not r["logged_in"] or r["assisted"]):
                continue
            if support == "assisted" and not r["assisted"]:
                continue
            fb = r["first_base"]
            rb = r["recent_base"]
            if goal in ("G1", "G2", "G3"):
                if not fb or fb["goal_scores"][goal]["half_passed"]:
                    continue
            if status == "tested" and not fb:
                continue
            if status == "untested" and fb:
                continue
            if status == "passed" and not (rb and rb["base_passed"]):
                continue
            if status == "failed" and not (rb and not rb["base_passed"]):
                continue
            if band != "all":
                if not fb:
                    continue
                sc = fb["score"]
                if band == "pass" and sc < 13:
                    continue
                if band == "mid" and not (10 <= sc <= 12):
                    continue
                if band == "low" and sc > 9:
                    continue
            clean = dict(r)
            clean.pop("_first_attempt", None)
            out.append(clean)
        out.sort(key=lambda x: (x["class_id"], x["student_id"]))
        return {"count": len(out), "students": out}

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
