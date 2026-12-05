"""Knowledge / reward gates for g6l11.

推荐／待审，非已批准：
- 知识达标：基础层 ≥13／16，且每个学习目标至少一半（G1/G2/G3/K1/D1）
- 奖励资格：基础层 ≥80%（即 ≥13／16），挑战不计；历史资格保留
- 法宝配额：整课 5 次（技能默认），持久化、不扣分但上报大屏
不得把第9／10课运行值写成已批准。
"""

from __future__ import annotations

BASE_TOTAL = 16
CHALLENGE_TOTAL = 4
# 推荐／待审，非已批准
KNOWLEDGE_THRESHOLD = 13
REWARD_THRESHOLD = 13
HINT_QUOTA = 5  # 推荐／待审，非已批准
KNOWLEDGE_LINE_NOTE = "recommended_base_13_of_16_and_half_per_goal_PENDING_REVIEW"
REWARD_LINE_NOTE = "recommended_any_base_13_of_16_sticky_PENDING_REVIEW"
HINT_NOTE = "recommended_quota_5_PENDING_REVIEW"

# goal tags on base items (internal). Each goal needs at least half correct.
# Populated by bank.GOAL_BASE_IDS; scoring accepts a map from summarize.


def knowledge_passed(latest_base_correct, per_goal_ok: bool | None = None) -> bool:
    if latest_base_correct is None:
        return False
    if int(latest_base_correct) < KNOWLEDGE_THRESHOLD:
        return False
    if per_goal_ok is False:
        return False
    return True


def reward_from_paper(base_correct) -> bool:
    if base_correct is None:
        return False
    return int(base_correct) * 100 >= BASE_TOTAL * 80  # >= 13


def summarize_attempts(
    attempts: list[dict],
    historical_reward: bool = False,
    per_goal_ok_latest: bool | None = None,
) -> dict:
    completed = [a for a in attempts if a.get("completed")]
    latest = completed[-1] if completed else None
    first = completed[0] if completed else None
    latest_base = latest["baseCorrect"] if latest else None
    latest_challenge = latest["challengeCorrect"] if latest else None
    # prefer attempt-level perGoalOk if present
    if latest is not None and "perGoalOk" in latest:
        per_goal_ok_latest = bool(latest["perGoalOk"])
    ever_reward = historical_reward or any(reward_from_paper(a.get("baseCorrect")) for a in completed)
    return {
        "first": _paper(first) if first else None,
        "latest": _paper(latest) if latest else None,
        "baseCorrect": latest_base,
        "baseTotal": BASE_TOTAL,
        "challengeCorrect": latest_challenge,
        "challengeTotal": CHALLENGE_TOTAL,
        "knowledgePassed": knowledge_passed(latest_base, per_goal_ok_latest),
        "rewardEligible": ever_reward,
        "mastery": None,
        "absent": latest is None,
        "knowledgeLine": KNOWLEDGE_LINE_NOTE,
        "rewardLine": REWARD_LINE_NOTE,
    }


def _paper(a: dict) -> dict:
    return {
        "baseCorrect": a.get("baseCorrect"),
        "challengeCorrect": a.get("challengeCorrect"),
        "at": a.get("at"),
        "knowledgePassed": knowledge_passed(a.get("baseCorrect"), a.get("perGoalOk")),
        "rewardEligiblePaper": reward_from_paper(a.get("baseCorrect")),
        "perGoalOk": a.get("perGoalOk"),
    }
