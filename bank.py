"""Formal item bank draft for g6l11.

评价命题修订稿（老师 2026-12-05 当次批准改题）— 待增量复审。
学生端不下发 goal／answer／explain／misconception／goalTags。
作图／读图题必须仍是微波炉示意图，不得改成直饮水图判分。
积木题用编程猫 Kitten 叫法；Python 填空仅挑战层。
达标线推荐／待审（PENDING_REVIEW），非已批准。
"""

from __future__ import annotations

from option_order import BANK_VERSION, PAPER_VERSION, shuffle_cards, shuffle_options

HIDDEN = ("answer", "explain", "misconception", "goal", "goalTags", "accept")

# Internal bank. goal/goalTags never sent to student client.
BANK = [
    # --- G1/K1 日常事件反馈 ~5 ---
    {
        "id": "g6l11-b01", "code": "B01", "tier": "base", "type": "single_choice", "literacy": "CT",
        "goal": "G1,K1", "goalTags": ["G1", "K1"],
        "prompt": "倒牛奶时，人主要靠什么获得反馈？",
        "options": [
            {"id": "A", "text": "牛奶盒上的广告语", "misconception": "M6"},
            {"id": "B", "text": "把倒奶过程再抄一遍", "misconception": "M2"},
            {"id": "C", "text": "观察杯子里的液面", "misconception": None},
            {"id": "D", "text": "机器自动报已倒够", "misconception": "M1"},
        ],
        "answer": "C",
        "explain": "人通过观察液面判断够不够，这是日常事件中的反馈信息。",
        "misconception": "M1",
    },
    {
        "id": "g6l11-b02", "code": "B02", "tier": "base", "type": "judgment", "literacy": "CT",
        "goal": "G1,K1", "goalTags": ["G1", "K1"],
        "prompt": "吹气降温时，人靠尝试或触碰判断温度，这属于获取反馈。对吗？",
        "options": [
            {"id": "A", "text": "对"},
            {"id": "B", "text": "不对"},
        ],
        "answer": "A",
        "explain": "尝试或触碰得到的温度信息，用于决定是否继续吹气，属于反馈。",
        "misconception": "M1",
    },
    {
        "id": "g6l11-b03", "code": "B03", "tier": "base", "type": "match", "literacy": "CT",
        "goal": "G1,K1", "goalTags": ["G1", "K1"],
        "prompt": "把日常事件和对应的反馈信息配对。",
        "left": ["做练习题后对答案", "倒牛奶看液面", "吹气给食物降温"],
        "right": ["与标准答案对比", "杯子液面高度", "尝试或触碰得到的温度"],
        "answer": {
            "做练习题后对答案": "与标准答案对比",
            "倒牛奶看液面": "杯子液面高度",
            "吹气给食物降温": "尝试或触碰得到的温度",
        },
        "explain": "反馈指向「人如何获得结果信息」，不是只抄过程。",
        "misconception": "M2",
    },
    {
        "id": "g6l11-b04", "code": "B04", "tier": "base", "type": "judgment", "literacy": "CT",
        "goal": "G1,K1", "goalTags": ["G1", "K1"],
        "prompt": "「人看见了结果」就等于「设备自己已经有反馈」。对吗？",
        "options": [
            {"id": "A", "text": "对"},
            {"id": "B", "text": "不对"},
        ],
        "answer": "B",
        "explain": "人看见结果是人在获取反馈；设备自己有反馈需要检测并把结果送回比较。",
        "misconception": "M1",
    },
    {
        "id": "g6l11-b05", "code": "B05", "tier": "base", "type": "single_choice", "literacy": "CT",
        "goal": "G1,K1", "goalTags": ["G1", "K1"],
        "prompt": "日常事件里，反馈主要帮助人们做什么？",
        "options": [
            {"id": "A", "text": "只装饰界面，完全不管实际效果如何", "misconception": "M6"},
            {"id": "B", "text": "根据结果调整做法，使效果更符合要求", "misconception": None},
            {"id": "C", "text": "保证一次就完美，以后再也不会有偏差", "misconception": "M8"},
            {"id": "D", "text": "把事情一次做完就结束，不再查看结果", "misconception": "M2"},
        ],
        "answer": "B",
        "explain": "反馈帮助人们发现偏差并调整做法，并不等于一次永远完美。",
        "misconception": "M8",
    },
    # --- G2/K1 人替设备 / 反馈作用 ~5 ---
    {
        "id": "g6l11-b06", "code": "B06", "tier": "base", "type": "single_choice", "literacy": "CT",
        "goal": "G2,K1", "goalTags": ["G2", "K1"],
        "prompt": "爸爸发现衣服没洗干净又开洗。他怎样获取反馈？",
        "options": [
            {"id": "A", "text": "洗衣机已自动改好程序", "misconception": "M1"},
            {"id": "B", "text": "只看洗衣时间到没到", "misconception": "M9"},
            {"id": "C", "text": "检查洗过的衣服是否干净", "misconception": None},
            {"id": "D", "text": "不用获取，随便再按一次", "misconception": "M2"},
        ],
        "answer": "C",
        "explain": "人检查衣服干净程度后决定再洗，是人在获取反馈。",
        "misconception": "M1",
    },
    {
        "id": "g6l11-b07", "code": "B07", "tier": "base", "type": "match", "literacy": "CT",
        "goal": "G2,K1", "goalTags": ["G2", "K1"],
        "prompt": "把「谁在获取反馈」与对应情境配对。",
        "left": ["小智加热后试探食物再加热", "只按时间加热、无人查看效果", "装有温度传感器的微波炉到温自动停"],
        "right": ["靠人获取反馈后再调整", "尚未获取反馈（仅按计时）", "设备自己检测获取反馈"],
        "answer": {
            "小智加热后试探食物再加热": "靠人获取反馈后再调整",
            "只按时间加热、无人查看效果": "尚未获取反馈（仅按计时）",
            "装有温度传感器的微波炉到温自动停": "设备自己检测获取反馈",
        },
        "explain": "人试探后再操作是靠人获取反馈；只按计时无人看效果则没有反馈；装传感器自动判断则是设备自己获取反馈。",
        "misconception": "M1",
    },
    {
        "id": "g6l11-b08", "code": "B08", "tier": "base", "type": "single_choice", "literacy": "CT",
        "goal": "G2,K1", "goalTags": ["G2", "K1"],
        "prompt": "洗衣后检查衣服、加热后试探食物：这两个过程中，谁在获取反馈？",
        "options": [
            {"id": "A", "text": "机器自己已经具备反馈", "misconception": "M1"},
            {"id": "B", "text": "完全没有反馈这件事", "misconception": "M7"},
            {"id": "C", "text": "只有直饮水才谈得上反馈", "misconception": "M6"},
            {"id": "D", "text": "要靠人去获取反馈", "misconception": None},
        ],
        "answer": "D",
        "explain": "例中是人在检查／试探后决定再操作，机器本身尚未自己获取反馈。",
        "misconception": "M1",
    },
    {
        "id": "g6l11-b09", "code": "B09", "tier": "base", "type": "single_choice", "literacy": "CT",
        "goal": "G2,K1", "goalTags": ["G2", "K1"],
        "prompt": "若让微波炉自己会看加热效果，较合理的是增加什么？",
        "options": [
            {"id": "A", "text": "去掉全部输出装置", "misconception": "M7"},
            {"id": "B", "text": "检测食物温度的装置", "misconception": None},
            {"id": "C", "text": "只把提示音开得更大", "misconception": "M2"},
            {"id": "D", "text": "换成直饮水示意图", "misconception": "M6"},
        ],
        "answer": "B",
        "explain": "设备要自己获取反馈，需要能检测与效果相关的信息（如食物温度）。",
        "misconception": "M4",
    },
    {
        "id": "g6l11-b10", "code": "B10", "tier": "base", "type": "single_choice", "literacy": "CT",
        "goal": "G2,K1", "goalTags": ["G2", "K1"],
        "prompt": "控制系统里的反馈，主要作用是？",
        "options": [
            {"id": "A", "text": "保证一次就完美，以后永远不再出现偏差", "misconception": "M8"},
            {"id": "B", "text": "把设定值全部删掉，图上只保留检测值", "misconception": "M5"},
            {"id": "C", "text": "发现结果与期望的偏差，再生成新指令", "misconception": None},
            {"id": "D", "text": "只要外壳看起来好看，就算完成了控制", "misconception": "M6"},
        ],
        "answer": "C",
        "explain": "反馈把输出侧结果送回，经比较后可生成新指令；不等于一次永远完美。",
        "misconception": "M8",
    },
    # --- G3/D1 作图／回边／比较 ~6；须含反例；绑定微波炉示意图 ---
    {
        "id": "g6l11-b11", "code": "B11", "tier": "base", "type": "single_choice", "literacy": "AL",
        "goal": "G3,D1", "goalTags": ["G3", "D1"],
        "prompt": "下图为无反馈微波炉过程。它还不能叫「含反馈示意图」，主要缺什么？",
        "diagramRef": "S3-01",
        "diagramKind": "microwave",
        "diagramNote": "观察下方的无反馈微波炉工作过程图，想想还缺少哪些关键环节。",
        "options": [
            {"id": "A", "text": "再画一个更大的输出框就算完成", "misconception": "M2"},
            {"id": "B", "text": "检测、与阈值比较，以及回边", "misconception": None},
            {"id": "C", "text": "把整张图改画成直饮水开链过程", "misconception": "M6"},
            {"id": "D", "text": "只在图旁标注「有反馈」四个字", "misconception": "M3"},
        ],
        "answer": "B",
        "explain": "含反馈须有检测、比较，以及把结果送回的回边；标签或加大输出不算。",
        "misconception": "M3",
    },
    {
        "id": "g6l11-b12", "code": "B12", "tier": "base", "type": "single_choice", "literacy": "AL",
        "goal": "G3,D1", "goalTags": ["G3", "D1"],
        "prompt": "给微波炉补反馈时，输入端应如何处理设定值与检测值？",
        "diagramRef": "S3-02",
        "diagramKind": "microwave",
        "diagramNote": "对照下方的微波炉含反馈工作过程示意图作答。",
        "options": [
            {"id": "A", "text": "只留检测值，把温度期望值全部删掉", "misconception": "M5"},
            {"id": "B", "text": "只留加热时间，不要温度阈值设定", "misconception": "M9"},
            {"id": "C", "text": "用外壳颜色深浅来代替温度设定", "misconception": "M6"},
            {"id": "D", "text": "同时保留温度期望值与检测数据", "misconception": None},
        ],
        "answer": "D",
        "explain": "反馈比较需要期望值（阈值）与检测数据同时存在，不能互相取代。",
        "misconception": "M5",
    },
    {
        "id": "g6l11-b13", "code": "B13", "tier": "base", "type": "match", "literacy": "AL",
        "goal": "G3,D1", "goalTags": ["G3", "D1"],
        "prompt": "对照微波炉含反馈图，把环节与其作用配对。",
        "diagramRef": "S3-02",
        "diagramKind": "microwave",
        "diagramNote": "对照下方的微波炉含反馈工作过程示意图作答。",
        "left": ["检测", "比较", "回边"],
        "right": ["取得食物温度数据", "检测数据与阈值对照后生成指令", "把结果信息送回输入／计算侧"],
        "answer": {
            "检测": "取得食物温度数据",
            "比较": "检测数据与阈值对照后生成指令",
            "回边": "把结果信息送回输入／计算侧",
        },
        "explain": "检测取得数据，比较生成指令，回边把结果送回，三者缺一不可。",
        "misconception": "M4",
    },
    {
        "id": "g6l11-b14", "code": "B14", "tier": "base", "type": "judgment", "literacy": "AL",
        "goal": "G3,D1", "goalTags": ["G3", "D1"],
        "prompt": "只有输入—计算—输出、没有检测和回边，能算「含反馈示意图」吗？",
        "diagramRef": "S3-01",
        "diagramKind": "microwave",
        "diagramNote": "观察下方的无反馈微波炉工作过程图（反例）。",
        "options": [
            {"id": "A", "text": "能"},
            {"id": "B", "text": "不能"},
        ],
        "answer": "B",
        "explain": "无检测与回边的开链过程不能算含反馈示意图。",
        "misconception": "M3",
    },
    {
        "id": "g6l11-b15", "code": "B15", "tier": "base", "type": "blocks", "literacy": "AL",
        "goal": "G3,D1", "goalTags": ["G3", "D1"],
        "prompt": "比无反馈微波炉，具备反馈时多出的两个关键过程，按合理顺序排出。",
        "diagramRef": "S3-02",
        "diagramKind": "microwave",
        "diagramNote": "对照下方的微波炉含反馈工作过程示意图作答。",
        "cards": ["检测食物温度", "把检测数据与期望值比较"],
        "answer": ["检测食物温度", "把检测数据与期望值比较"],
        "explain": "具备反馈时，多了检测，以及把检测数据与期望值比较。",
        "misconception": "M4",
    },
    {
        "id": "g6l11-b16", "code": "B16", "tier": "base", "type": "blocks", "literacy": "AL",
        "goal": "G3,D1", "goalTags": ["G3", "D1"],
        "prompt": "用编程猫 Kitten 积木思路，排出「检测→比较→生成指令」的顺序。",
        "diagramRef": "S3-02",
        "diagramKind": "microwave",
        "diagramNote": "对照下方的微波炉含反馈工作过程示意图作答。",
        "cards": ["检测食物温度", "与期望值比较", "生成加热或不加热指令"],
        "answer": ["检测食物温度", "与期望值比较", "生成加热或不加热指令"],
        "kittenNote": "积木题用编程猫 Kitten 叫法；本题为顺序卡，非真实 Kitten 工程文件。",
        "explain": "先检测，再比较，再生成加热或不加热的指令。",
        "misconception": "M2",
    },
    # --- challenge 4（只加分） ---
    {
        "id": "g6l11-c01", "code": "C01", "tier": "challenge", "type": "single_choice", "literacy": "CT",
        "goal": "G2,G3", "goalTags": ["G2", "G3"],
        "prompt": "若洗衣机按「干净程度」决定是否继续洗，它最需要增加什么？",
        "options": [
            {"id": "A", "text": "只把机壳换成全透明，方便人眼观察", "misconception": "M6"},
            {"id": "B", "text": "取消洗涤相关输出，机器不再动作", "misconception": "M7"},
            {"id": "C", "text": "增加反映干净程度的检测（如浊度）", "misconception": None},
            {"id": "D", "text": "改画直饮水图来代替洗衣机过程图", "misconception": "M6"},
        ],
        "answer": "C",
        "explain": "要按干净程度决策，需要能反映干净程度的检测信息，再与阈值比较。",
        "misconception": "M10",
    },
    {
        "id": "g6l11-c02", "code": "C02", "tier": "challenge", "type": "match", "literacy": "CT",
        "goal": "G2,G3", "goalTags": ["G2", "G3"],
        "prompt": "避障机器人情境：把现象与是否体现反馈配对。",
        "left": ["检测到障碍后停下或转向", "始终直走、撞到也不改方向", "只把外壳漆成更醒目的颜色"],
        "right": ["体现检测并调整", "未根据结果调整", "与反馈无关的外观改动"],
        "answer": {
            "检测到障碍后停下或转向": "体现检测并调整",
            "始终直走、撞到也不改方向": "未根据结果调整",
            "只把外壳漆成更醒目的颜色": "与反馈无关的外观改动",
        },
        "explain": "能检测障碍并把信息用于调整运动，才与反馈相关。",
        "misconception": "M2",
    },
    {
        "id": "g6l11-c03", "code": "C03", "tier": "challenge", "type": "single_choice", "literacy": "AL",
        "goal": "G3,D1", "goalTags": ["G3", "D1"],
        "prompt": "直饮水若要自己「刚好能用」，迁移时仍应保留哪类结构？",
        "diagramRef": "S3-02",
        "diagramKind": "microwave",
        "diagramNote": "参考下方含反馈微波炉示意图，思考迁移时应保留哪些核心结构。",
        "options": [
            {"id": "A", "text": "删掉检测环节，只保留开链加热过程", "misconception": "M3"},
            {"id": "B", "text": "期望值、检测、比较与回边", "misconception": None},
            {"id": "C", "text": "只用直饮水图顶替本课微波炉主证据", "misconception": "M6"},
            {"id": "D", "text": "把回边错接到无关的风扇转速数据上", "misconception": "M2"},
        ],
        "answer": "B",
        "explain": "迁移仍须保留期望值、检测、比较与回边；主证据仍是微波炉图。",
        "misconception": "M6",
    },
    {
        "id": "g6l11-c04", "code": "C04", "tier": "challenge", "type": "python_fill", "literacy": "AL",
        "goal": "G3,D1", "goalTags": ["G3", "D1"],
        "prompt": "补全：若 detected < setpoint，应执行加热。请填入动作指令（可填 heat 或 加热，挑战层只加分）。",
        "diagramRef": "S3-02",
        "diagramKind": "microwave",
        "diagramNote": "参考下方微波炉含反馈比较逻辑完成填空。",
        "template": "if detected < setpoint:\\n    action = ____",
        "answer": "heat",
        "accept": ["heat", "'heat'", '"heat"', "加热", "继续加热"],
        "explain": "检测值低于设定阈值时，应继续加热。",
        "misconception": "M9",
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


def _public_options(student_id: str, question_id: str, options: list[dict]) -> list[dict]:
    """Strip misconception from options before shuffle / student delivery."""
    cleaned = [{"id": o["id"], "text": o["text"]} for o in options]
    return shuffle_options(student_id, question_id, cleaned)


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
    # Diagram binding for client (microwave only; never drink).
    if "diagramRef" in q:
        out["diagramRef"] = q["diagramRef"]
    if "diagramKind" in q:
        out["diagramKind"] = q["diagramKind"]
    if "diagramNote" in q:
        out["diagramNote"] = q["diagramNote"]
    if q["type"] in {"single_choice", "judgment", "flowchart_complete"}:
        out["options"] = _public_options(student_id, q["id"], q["options"])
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
    # Options must not leak misconception either.
    for opt in out.get("options") or []:
        assert "misconception" not in opt
        assert "explain" not in opt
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
        val = str(response).strip().lower()
        accept = [str(x).strip().lower() for x in (q.get("accept") or [q["answer"]])]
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


def format_answer_text(q: dict) -> str:
    ans = q.get("answer")
    typ = q.get("type")
    if typ in {"single_choice", "flowchart_complete", "judgment"}:
        for opt in q.get("options") or []:
            if opt.get("id") == ans:
                return str(opt.get("text") or ans)
        return str(ans)
    if typ in {"order", "blocks"} and isinstance(ans, list):
        return " → ".join(str(x) for x in ans)
    if typ == "match" and isinstance(ans, dict):
        return "；".join(f"{k} → {v}" for k, v in ans.items())
    return str(ans or "")


def review_wrong_items(by_item: dict, include_challenge: bool = False) -> list[dict]:
    """Build student-facing post-submit feedback for missed items (no internal goal/misconception codes)."""
    out: list[dict] = []
    for q in BANK:
        if q["tier"] == "challenge" and not include_challenge:
            continue
        res = by_item.get(q["id"])
        if res is True:
            continue
        out.append({
            "code": q.get("code") or q["id"],
            "tier": q["tier"],
            "prompt": q.get("prompt") or "",
            "correctAnswer": format_answer_text(q),
            "explain": q.get("explain") or "",
            "unanswered": res is None,
        })
    return out
