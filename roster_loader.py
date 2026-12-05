"""Load formal or fictional rosters. Formal file is read-only and never overwritten."""

from __future__ import annotations

import json
import os
from collections import Counter

from store import CLASS_COUNTS

FORMAL_PATH = os.path.join(os.path.dirname(__file__), "private", "roster.json")

# 测试默认虚构名单（不提交真实姓名）
TEST_ROSTER = [
    {"id": "test-601-01", "classId": "601", "name": "体验员甲", "test": True},
    {"id": "test-601-02", "classId": "601", "name": "体验员乙", "test": True},
    {"id": "test-602-01", "classId": "602", "name": "体验员丙", "test": True},
    {"id": "test-602-02", "classId": "602", "name": "体验员丁", "test": True},
    {"id": "test-603-01", "classId": "603", "name": "体验员戊", "test": True},
    {"id": "test-604-01", "classId": "604", "name": "体验员己", "test": True},
    {"id": "test-605-01", "classId": "605", "name": "体验员庚", "test": True},
    {"id": "test-606-01", "classId": "606", "name": "体验员辛", "test": True},
]


def load_formal(path: str = FORMAL_PATH) -> list[dict]:
    if not os.path.isfile(path):
        raise FileNotFoundError(path)
    with open(path, encoding="utf-8") as f:
        data = json.load(f)
    if not isinstance(data, list) or len(data) != 314:
        raise ValueError("formal roster must have 314 students")
    counts = Counter(row["classId"] for row in data)
    if dict(counts) != CLASS_COUNTS:
        raise ValueError(f"class counts mismatch: {dict(counts)}")
    ids = [row["id"] for row in data]
    if len(set(ids)) != 314:
        raise ValueError("duplicate formal id")
    return [{"id": r["id"], "classId": r["classId"], "name": r["name"]} for r in data]


def resolve_roster(test_mode: bool, formal: bool = False) -> tuple[list[dict], bool]:
    if formal and not test_mode:
        return load_formal(), False
    return [dict(r) for r in TEST_ROSTER], True
