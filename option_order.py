"""Lesson-level option shuffle. Bank/paper versions are draft pending independent review."""

from __future__ import annotations

import hashlib
import json

# 编程侧起草，待独审 — 非老师已批准
BANK_VERSION = "g6l11-draft-v1-20261205-pending-review"
PAPER_VERSION = "g6l11-paper-A-draft-v1-20261205-pending-review"


def option_key(student_id: str, question_id: str, option_id: str) -> str:
    seed = json.dumps(
        [BANK_VERSION, PAPER_VERSION, student_id, question_id, option_id],
        ensure_ascii=False,
        separators=(",", ":"),
    )
    return hashlib.sha256(seed.encode()).hexdigest()


def shuffle_options(student_id: str, question_id: str, options: list[dict]) -> list[dict]:
    keyed = []
    for opt in options:
        oid = str(opt["id"])
        keyed.append({
            "id": oid,
            "text": opt["text"],
            "key": option_key(student_id, question_id, oid),
        })
    keyed.sort(key=lambda o: (o["key"], o["id"]))
    return [{"id": o["id"], "text": o["text"]} for o in keyed]


def shuffle_cards(student_id: str, question_id: str, cards: list[str]) -> list[dict]:
    options = [{"id": f"c{i}", "text": text} for i, text in enumerate(cards)]
    return shuffle_options(student_id, question_id, options)
