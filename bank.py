"""Formal item bank draft for g6l11.

编程侧按终稿结构起草、待独审 — 非老师已批准。
学生端不下发 goal／answer／explain／misconception。
作图题必须仍是微波炉含反馈图，不得改成直饮水图判分。
积木题用编程猫 Kitten 叫法；Python 填空仅挑战层。
"""

from __future__ import annotations

from option_order import BANK_VERSION, PAPER_VERSION, shuffle_cards, shuffle_options

HIDDEN = ("answer", "explain", "misconception", "goal", "goalTags")

# Internal bank. goal/goalTags never sent to student client.
BANK = [
    # --- G1/K1 日常事件反馈 ~5 ---
    {
        "id": "g6l11-b01", "code": "B01", "tier": "base", "type": "single_choice", "literacy": "CT",
        "goal": "G1,K1", "goalTags": ["G1", "K1"],
        "prompt": "倒牛奶时，人主要靠什么获得反馈？",
        "options": [
            {"id": "A", "text": "观察杯子液面"},
            {"id": "B", "text": "牛奶盒上的广告"},
            {"id": "C", "text": "机器自己报数"},
            {"id": "D", "text": "把过程再抄一遍"},
        ],
        "answer": "A",
        "explain": "人通过观察液面知道够不够，这是日常事件中的反馈。",
        "misconception": "M1",
    },
    {
        "id": "g6l11-b02", "code": "B02", "tier": "base", "type": "single_choice", "literacy": "CT",
        "goal": "G1,K1", "goalTags": ["G1", "K1"],
        "prompt": "吹气给碗里食物降温时，反馈信息从哪来？",
        "options": [
            {"id": "A", "text": "尝试或触碰食物判断温度"},
            {"id": "B", "text": "只看碗的颜色"},
            {"id": "C", "text": "碗自己发出指令"},
            {"id": "D", "text": "把「不断吹气」再写进反馈列"},
        ],
        "answer": "A",
    },
    {
        "id": "g6l11-b03", "code": "B03", "tier": "base", "type": "match", "literacy": "CT",
        "goal": "G1,K1", "goalTags": ["G1", "K1"],
        "prompt": "把事件和对应的反馈配对。",
        "left": ["做练习题对答案", "用手试直饮水温再决定要不要再接"],
        "right": ["与答案对比", "手感到的温度信息"],
        "answer": {"做练习题对答案": "与答案对比", "用手试直饮水温再决定要不要再接": "手感到的温度信息"},
    },
    {
        "id": "g6l11-b04", "code": "B04", "tier": "base", "type": "judgment", "literacy": "CT",
        "goal": "G1,K1", "goalTags": ["G1", "K1"],
        "prompt": "「人看见了结果」就等于「系统自己已经有反馈」。对吗？",
        "options": [{"id": "A", "text": "对"}, {"id": "B", "text": "不对"}],
        "answer": "B",
        "misconception": "M1",
    },
    {
        "id": "g6l11-b05", "code": "B05", "tier": "base", "type": "single_choice", "literacy": "CT",
        "goal": "G1,K1", "goalTags": ["G1", "K1"],
        "prompt": "日常事件里，反馈主要帮助人们做什么？",
        "options": [
            {"id": "A", "text": "根据结果调整做法，让效果更符合要求"},
            {"id": "B", "text": "把事情一次做完就结束，不再看结果"},
            {"id": "C", "text": "只装饰界面，不管效果"},
            {"id": "D", "text": "自动等于系统闭环（本课不要求这个说法）"},
        ],
        "answer": "A",
    },
    # --- G2/K1 人替设备 / 反馈作用 ~5 ---
    {
        "id": "g6l11-b06", "code": "B06", "tier": "base", "type": "single_choice", "literacy": "CT",
        "goal": "G2,K1", "goalTags": ["G2", "K1"],
        "prompt": "爸爸发现衣服没洗干净又开洗。他怎样获取反馈？",
        "options": [
            {"id": "A", "text": "检查洗过的衣服"},
            {"id": "B", "text": "洗衣机自己已经改好了程序"},
            {"id": "C", "text": "只看洗衣时间到没到"},
            {"id": "D", "text": "不用获取，随便再按一次"},
        ],
        "answer": "A",
    },
    {
        "id": "g6l11-b07", "code": "B07", "tier": "base", "type": "single_choice", "literacy": "CT",
        "goal": "G2,K1", "goalTags": ["G2", "K1"],
        "prompt": "小智用微波炉加热后觉得没热透又加热。他怎样获取反馈？",
        "options": [
            {"id": "A", "text": "试探食物够不够热"},
            {"id": "B", "text": "微波炉自己检测并改挡位"},
            {"id": "C", "text": "只看外壳灯闪不闪"},
            {"id": "D", "text": "改成直饮水图来判断"},
        ],
        "answer": "A",
    },
    {
        "id": "g6l11-b08", "code": "B08", "tier": "base", "type": "single_choice", "literacy": "CT",
        "goal": "G2,K1", "goalTags": ["G2", "K1"],
        "prompt": "上面洗衣和加热的例子，要不要靠人去获取反馈？",
        "options": [
            {"id": "A", "text": "要靠人去获取"},
            {"id": "B", "text": "机器自己已经有反馈"},
            {"id": "C", "text": "完全没有反馈这件事"},
            {"id": "D", "text": "只有直饮水才有反馈"},
        ],
        "answer": "A",
    },
    {
        "id": "g6l11-b09", "code": "B09", "tier": "base", "type": "single_choice", "literacy": "CT",
        "goal": "G2,K1", "goalTags": ["G2", "K1"],
        "prompt": "若让微波炉自己会看效果，较合理的是增加什么？",
        "options": [
            {"id": "A", "text": "检测食物温度的装置"},
            {"id": "B", "text": "只把提示音开大"},
            {"id": "C", "text": "换成直饮水示意图"},
            {"id": "D", "text": "去掉所有输出"},
        ],
        "answer": "A",
    },
    {
        "id": "g6l11-b10", "code": "B10", "tier": "base", "type": "single_choice", "literacy": "CT",
        "goal": "G2,K1", "goalTags": ["G2", "K1"],
        "prompt": "控制系统里的反馈，主要作用是？",
        "options": [
            {"id": "A", "text": "发现结果与期望的偏差，再生成新指令"},
            {"id": "B", "text": "保证一次就完美、永远不再有偏差"},
            {"id": "C", "text": "把设定值删掉，只留检测值"},
            {"id": "D", "text": "本课就要学会说「闭环」这个词"},
        ],
        "answer": "A",
    },
    # --- G3/D1 作图／回边／比较 ~6；须含反例 ---
    {
        "id": "g6l11-b11", "code": "B11", "tier": "base", "type": "single_choice", "literacy": "AL",
        "goal": "G3,D1", "goalTags": ["G3", "D1"],
        "prompt": "给微波炉补反馈时，输入端应保留什么？",
        "options": [
            {"id": "A", "text": "设定的温度期望值"},
            {"id": "B", "text": "只留检测值，删掉期望值"},
            {"id": "C", "text": "直饮水出水温度"},
            {"id": "D", "text": "外壳颜色"},
        ],
        "answer": "A",
    },
    {
        "id": "g6l11-b12", "code": "B12", "tier": "base", "type": "single_choice", "literacy": "AL",
        "goal": "G3,D1", "goalTags": ["G3", "D1"],
        "prompt": "具备反馈的微波炉，计算环节应改成？",
        "options": [
            {"id": "A", "text": "检测到的温度数据与期望值比较，生成指令"},
            {"id": "B", "text": "只按加热时间生成指令，不比较"},
            {"id": "C", "text": "只显示广告语"},
            {"id": "D", "text": "改画直饮水开链图"},
        ],
        "answer": "A",
    },
    {
        "id": "g6l11-b13", "code": "B13", "tier": "base", "type": "single_choice", "literacy": "AL",
        "goal": "G3,D1", "goalTags": ["G3", "D1"],
        "prompt": "图中「回边」应把什么送回比较？",
        "options": [
            {"id": "A", "text": "检测到的温度数据"},
            {"id": "B", "text": "班级名单"},
            {"id": "C", "text": "直饮水是否够烫的标签"},
            {"id": "D", "text": "与本图无关的风扇转速"},
        ],
        "answer": "A",
    },
    {
        "id": "g6l11-b14", "code": "B14", "tier": "base", "type": "judgment", "literacy": "AL",
        "goal": "G3,D1", "goalTags": ["G3", "D1"],
        "prompt": "只有输入—计算—输出、没有检测和回边，能算「含反馈示意图」吗？",
        "options": [{"id": "A", "text": "能"}, {"id": "B", "text": "不能"}],
        "answer": "B",
    },
    {
        "id": "g6l11-b15", "code": "B15", "tier": "base", "type": "single_choice", "literacy": "AL",
        "goal": "G3,D1", "goalTags": ["G3", "D1"],
        "prompt": "比无反馈微波炉，具备反馈时多了哪两个过程？",
        "options": [
            {"id": "A", "text": "检测，以及把检测数据与期望值比较"},
            {"id": "B", "text": "换颜色，以及加大音量"},
            {"id": "C", "text": "改成直饮水图，以及删除输出"},
            {"id": "D", "text": "只增加一个装饰框"},
        ],
        "answer": "A",
    },
    {
        "id": "g6l11-b16", "code": "B16", "tier": "base", "type": "blocks", "literacy": "AL",
        "goal": "G3,D1", "goalTags": ["G3", "D1"],
        "prompt": "用编程猫 Kitten 积木思路，排出「检测→比较→生成指令」的顺序。",
        "cards": ["检测食物温度", "与期望值比较", "生成加热或不加热指令"],
        "answer": ["检测食物温度", "与期望值比较", "生成加热或不加热指令"],
        "kittenNote": "积木题用编程猫 Kitten 叫法；本题为顺序卡，非真实 Kitten 工程文件。",
    },
    # --- challenge 4 ---
    {
        "id": "g6l11-c01", "code": "C01", "tier": "challenge", "type": "single_choice", "literacy": "CT",
        "goal": "G2,G3", "goalTags": ["G2", "G3"],
        "prompt": "若洗衣机按「干净程度」决定是否继续洗，它最需要增加什么检测？",
        "options": [
            {"id": "A", "text": "能反映干净程度的检测（如水质／浊度类）"},
            {"id": "B", "text": "只把外壳换成透明"},
            {"id": "C", "text": "改画直饮水图代替洗衣机"},
            {"id": "D", "text": "取消所有输出"},
        ],
        "answer": "A",
    },
    {
        "id": "g6l11-c02", "code": "C02", "tier": "challenge", "type": "single_choice", "literacy": "CT",
        "goal": "G2,G3", "goalTags": ["G2", "G3"],
        "prompt": "避障机器人能停下或转向，和「有反馈」最相关的是？",
        "options": [
            {"id": "A", "text": "能检测障碍并把数据送回比较，再调整运动"},
            {"id": "B", "text": "外壳颜色更醒目"},
            {"id": "C", "text": "程序里完全不看周围"},
            {"id": "D", "text": "必须先学会说「闭环」"},
        ],
        "answer": "A",
    },
    {
        "id": "g6l11-c03", "code": "C03", "tier": "challenge", "type": "single_choice", "literacy": "AL",
        "goal": "G3,D1", "goalTags": ["G3", "D1"],
        "prompt": "直饮水若要自己「刚好能用」，迁移作图时仍应保留什么结构？",
        "options": [
            {"id": "A", "text": "期望值、检测、比较与回边（本课主证据仍是微波炉图）"},
            {"id": "B", "text": "只用直饮水图顶替本课微波炉主证据"},
            {"id": "C", "text": "删掉检测，只留开链"},
            {"id": "D", "text": "把回边画到无关的风扇上"},
        ],
        "answer": "A",
    },
    {
        "id": "g6l11-c04", "code": "C04", "tier": "challenge", "type": "python_fill", "literacy": "AL",
        "goal": "G3,D1", "goalTags": ["G3", "D1"],
        "prompt": "补全：若 detected < setpoint，应选择加热。请填空（挑战层 Python，仅加分）。",
        "template": "if detected < setpoint:\\n    action = ____",
        "answer": "heat",
        "accept": ["heat", "'heat'", '"heat"', "加热"],
    },
]

BY_ID = {q["id"]: q for q in BANK}
BASE_IDS = [q["id"] for q in BANK if q["tier"] == "base"]
CHALLENGE_IDS = [q["id"] for q in BANK if q["tier"] == "challenge"]

# goal -> base question ids (for half-per-goal knowledge line)
GOAL_BASE_IDS: dict[str, list[str]] = {}
for q in BANK:
    if q["tier"] != "base":
        continue
    for g in q.get("goalTags") or []:
        GOAL_BASE_IDS.setdefault(g, []).append(q["id"])


def get(qid: str) -> dict:
    return BY_ID[qid]


def public_question(qid: str, student_id: str) -> dict:
    q = get(qid)
    out = {
        "id": q["id"],
        "code": q["code"],
        "tier": q["tier"],
        "type": q["type"],
        "literacy": q["literacy"],
        "prompt": q["prompt"],
    }
    if "kittenNote" in q:
        out["kittenNote"] = q["kittenNote"]
    if "template" in q:
        out["template"] = q["template"]
    if q["type"] in {"single_choice", "judgment", "flowchart_complete"}:
        out["options"] = shuffle_options(student_id, q["id"], q["options"])
    elif q["type"] in {"order", "blocks"}:
        out["cards"] = shuffle_cards(student_id, q["id"], q["cards"])
    elif q["type"] == "match":
        left = [{"id": f"l{i}", "text": t} for i, t in enumerate(q["left"])]
        right = [{"id": f"r{i}", "text": t} for i, t in enumerate(q["right"])]
        out["left"] = shuffle_options(student_id, q["id"] + "-L", left)
        out["right"] = shuffle_options(student_id, q["id"] + "-R", right)
    elif q["type"] == "python_fill":
        pass
    for key in HIDDEN:
        assert key not in out
    return out


def public_paper(student_id: str, include_challenge: bool = False) -> list[dict]:
    ids = list(BASE_IDS) + (list(CHALLENGE_IDS) if include_challenge else [])
    return [public_question(qid, student_id) for qid in ids]


def grade_item(qid: str, response) -> bool:
    q = get(qid)
    typ = q["type"]
    if typ in {"single_choice", "flowchart_complete", "judgment"}:
        return response == q["answer"]
    if typ in {"order", "blocks"}:
        if isinstance(response, list) and response and isinstance(response[0], dict):
            texts = [item.get("text") for item in response]
        else:
            texts = list(response or [])
        return texts == q["answer"]
    if typ == "match":
        if not isinstance(response, dict):
            return False
        expected = q["answer"]
        if set(response.keys()) == set(expected.keys()):
            return all(response.get(k) == expected[k] for k in expected)
        return response == expected
    if typ == "python_fill":
        if response is None:
            return False
        val = str(response).strip()
        accept = q.get("accept") or [q["answer"]]
        return val in accept
    return False


def per_goal_ok(by_item: dict) -> bool:
    """每个学习目标至少一半（推荐／待审）。"""
    for goal, ids in GOAL_BASE_IDS.items():
        if not ids:
            continue
        correct = sum(1 for qid in ids if by_item.get(qid) is True)
        if correct * 2 < len(ids):
            return False
    return True


def grade_paper(responses: dict) -> dict:
    by_item = {
        qid: (grade_item(qid, responses[qid]) if qid in responses and responses[qid] not in (None, "", [], {}) else None)
        for qid in BASE_IDS + CHALLENGE_IDS
    }
    base_correct = sum(1 for qid in BASE_IDS if by_item.get(qid) is True)
    challenge_correct = sum(1 for qid in CHALLENGE_IDS if by_item.get(qid) is True)
    unanswered = [qid for qid in BASE_IDS + CHALLENGE_IDS if by_item.get(qid) is None]
    return {
        "baseCorrect": base_correct,
        "challengeCorrect": challenge_correct,
        "unanswered": unanswered,
        "byItem": by_item,
        "perGoalOk": per_goal_ok(by_item),
        "bankVersion": BANK_VERSION,
        "paperVersion": PAPER_VERSION,
        "reviewStatus": "draft_pending_independent_review",
    }
