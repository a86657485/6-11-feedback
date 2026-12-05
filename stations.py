"""Station pass rules and first-learn / intro copy. No G/K/D in student-facing strings."""

from __future__ import annotations

STATION_ORDER = ("station1", "station2", "station3")

THREE_QUESTIONS = {
    "station1": {
        "what": "接的水一会儿烫、一会儿凉。",
        "who": "帮陈老师先从表里找：人怎么知道结果。",
        "check": "做完能看出：谁在看结果、怎样再调整。",
    },
    "station2": {
        "what": "队服不净、饭盒不热，总要人再按一次。",
        "who": "帮值日生分清：是人在看效果，还是机器自己知道。",
        "check": "做完能判断：这两台要不要靠人获取反馈。",
    },
    "station3": {
        "what": "热餐老不热透，机器好像不知道好了没有。",
        "who": "请你在这张微波炉图上补上会看效果的画法。",
        "check": "做完能验证：图上有检测、比较，还有回边。",
    },
}

FIRST_LEARN = {
    "station1": {
        "title": "先看一看：事件里的反馈",
        "asset": "textbook/p-054.png",
        "seconds": 40,
        "lines": [
            "反馈，是人根据结果获得的信息。",
            "表上有「事件／过程／反馈」三列。",
            "示范：倒牛奶时，人观察杯子液面。",
        ],
    },
    "station2": {
        "title": "先看一看：人替设备看效果",
        "asset": "textbook/p-055.png",
        "seconds": 40,
        "lines": [
            "爸爸检查衣服，觉得不净，再开洗。",
            "小智试探食物，觉得不热，再加热。",
            "这两次都是人去获取反馈，再决定要不要再开。",
        ],
    },
    "station3": {
        "title": "先看一看：无反馈微波炉图缺什么",
        "asset": "textbook/p-056.png",
        "seconds": 45,
        "lines": [
            "这张是没有反馈的微波炉工作过程图。",
            "要增加：检测食物温度，再和希望温度比较。",
            "还要把检测结果用回边送回去。",
        ],
    },
}

# S1 textbook rows (feedback column empty for students). Demo row milk is illustrated, not scored alone.
S1_TABLE = [
    {
        "id": "milk",
        "event": "往杯子里倒牛奶",
        "process": "倒少了，继续倒",
        "demo": True,
        "answers": {"observe_level"},
    },
    {
        "id": "blow",
        "event": "通过吹气的方式给碗里的食物降温",
        "process": "不断吹气，直到温度合适为止",
        "demo": False,
        "answers": {"touch_or_taste"},
    },
    {
        "id": "homework",
        "event": "做练习题",
        "process": "对答案时发现错了，继续思考，然后改正",
        "demo": False,
        "answers": {"compare_answer"},
    },
]

S1_FEEDBACK_OPTIONS = [
    {"id": "observe_level", "text": "观察杯子的液面／水平面"},
    {"id": "touch_or_taste", "text": "尝试或触碰食物判断温度"},
    {"id": "compare_answer", "text": "与答案对比"},
    {"id": "copy_process", "text": "把过程再写一遍"},  # trap
    {"id": "machine_self", "text": "机器自己已经知道结果"},  # trap M1
]

S1_CAMPUS = {
    "CAMPUS-1": {
        "event": "用手试直饮水温，再决定要不要再接",
        "process_ok": {"try_adjust"},
        "feedback_ok": {"hand_temp"},
    },
    "CAMPUS-2": {
        "event": "把运动水杯倒到刻度线",
        "process_ok": {"pour_scale"},
        "feedback_ok": {"eye_scale"},
    },
    "CAMPUS-3": {
        "event": "核对体育课得分",
        "process_ok": {"check_score"},
        "feedback_ok": {"compare_score"},
    },
}

S1_CAMPUS_PROCESS = [
    {"id": "try_adjust", "text": "接一点→用手背试温→偏烫／偏凉再调整再接"},
    {"id": "pour_scale", "text": "倒少了继续倒，倒过了倒出一点"},
    {"id": "check_score", "text": "对过记分表发现错了，再改正"},
    {"id": "just_pour", "text": "一直倒，不问结果"},
]

S1_CAMPUS_FEEDBACK = [
    {"id": "hand_temp", "text": "手感到的温度信息，据此调整是否继续接／换口"},
    {"id": "eye_scale", "text": "眼睛看刻度／液面"},
    {"id": "compare_score", "text": "与记分／答案对比"},
    {"id": "machine_knows", "text": "直饮机自己已经反馈好了"},
]

# S2 answers
S2_OK = {
    "q1": "check_clothes",
    "q2": "probe_food",
    "q3": "need_human",
    "q4_device": {"temp_sensor", "clean_sensor"},
    "q4_info": {"temp_data", "clean_data"},
}

S2_OPTIONS = {
    "q1": [
        {"id": "check_clothes", "text": "检查洗过的衣服，发现不够干净"},
        {"id": "machine_beep", "text": "洗衣机自己响一声就知道"},
        {"id": "guess", "text": "随便猜一下"},
    ],
    "q2": [
        {"id": "probe_food", "text": "试探食物，觉得不够热"},
        {"id": "timer_only", "text": "只看加热时间到没到"},
        {"id": "ignore", "text": "不用管，直接再按一次"},
    ],
    "q3": [
        {"id": "need_human", "text": "要靠人去获取反馈信息"},
        {"id": "already_system", "text": "机器自己已经有反馈了"},
        {"id": "no_feedback", "text": "这里完全没有反馈这件事"},
    ],
    "q4_device": [
        {"id": "temp_sensor", "text": "增加检测食物温度的装置"},
        {"id": "clean_sensor", "text": "增加检测干净程度／水质的装置"},
        {"id": "louder_beep", "text": "只把提示音开大一点"},
        {"id": "drink_stand", "text": "改成画直饮水图"},  # trap — not S3 substitute
    ],
    "q4_info": [
        {"id": "temp_data", "text": "检测到的温度数据"},
        {"id": "clean_data", "text": "检测到的干净程度／水质数据"},
        {"id": "color_only", "text": "只看外壳颜色"},
    ],
}

# S3 effective draft structure
S3_REQUIRED = {
    "input": "setpoint_temp",
    "output": "heat_or_not",
    "detect": True,
    "edge_back": True,
    "compute": "compare_then_command",
    "no_replace_setpoint": True,
}


def evaluate(station: str, payload: dict) -> dict:
    if station == "station1":
        return _eval_s1(payload)
    if station == "station2":
        return _eval_s2(payload)
    if station == "station3":
        return _eval_s3(payload)
    raise ValueError("unknown station")


def _eval_s1(payload: dict) -> dict:
    table = payload.get("tableAnswers") or {}
    # require non-demo rows correct
    ok_rows = []
    for row in S1_TABLE:
        if row["demo"]:
            continue
        ans = table.get(row["id"])
        ok = ans in row["answers"]
        ok_rows.append(ok)
    e1 = all(ok_rows) and len(ok_rows) >= 2
    campus_id = payload.get("campusEventId")
    proc = payload.get("campusProcessId")
    fb = payload.get("campusFeedbackId")
    e2 = False
    if campus_id in S1_CAMPUS:
        spec = S1_CAMPUS[campus_id]
        e2 = proc in spec["process_ok"] and fb in spec["feedback_ok"]
    passed = bool(e1 and e2)
    return {
        "passed": passed,
        "evidence": {
            "e1_table": e1,
            "e2_campus": e2,
            "campusEventId": campus_id,
            "learnDone": bool(payload.get("learnDone")),
        },
    }


def _eval_s2(payload: dict) -> dict:
    q1 = payload.get("q1") == S2_OK["q1"]
    q2 = payload.get("q2") == S2_OK["q2"]
    q3 = payload.get("q3") == S2_OK["q3"]
    e3 = q1 and q2 and q3
    d = payload.get("q4Device")
    info = payload.get("q4Info")
    e4 = d in S2_OK["q4_device"] and info in S2_OK["q4_info"]
    # coherent pairs preferred but accept either valid device+info for skeleton
    if d == "temp_sensor" and info != "temp_data":
        e4 = False
    if d == "clean_sensor" and info != "clean_data":
        e4 = False
    if d == "drink_stand":
        e4 = False
    passed = bool(e3 and e4)
    return {
        "passed": passed,
        "evidence": {
            "e3_human": e3,
            "e4_device": e4,
            "observePlayed": bool(payload.get("observePlayed")),  # not a pass condition
            "learnDone": bool(payload.get("learnDone")),
        },
    }


def _eval_s3(payload: dict) -> dict:
    # Diagram structure — microwave feedback only; drink diagrams rejected
    if payload.get("diagramKind") == "drink":
        return {"passed": False, "evidence": {"e5_draft": False, "reject": "drink_not_allowed"}}
    e5 = (
        payload.get("input") == S3_REQUIRED["input"]
        and payload.get("output") == S3_REQUIRED["output"]
        and bool(payload.get("detect"))
        and bool(payload.get("edgeBack"))
        and payload.get("compute") == S3_REQUIRED["compute"]
        and not bool(payload.get("replacedSetpoint"))
    )
    # E6: two added processes — detect + compare
    procs = set(payload.get("twoProcesses") or [])
    e6 = procs == {"detect", "compare"} or procs == {"检测", "比较"}
    # Accept id forms
    if set(payload.get("twoProcesses") or []) == {"detect", "compare"}:
        e6 = True
    passed = bool(e5 and e6)
    return {
        "passed": passed,
        "evidence": {
            "e5_draft": e5,
            "e6_two_processes": e6,
            "simPlayed": bool(payload.get("simPlayed")),  # not a pass condition
            "edgeVideoPlayed": bool(payload.get("edgeVideoPlayed")),
            "learnDone": bool(payload.get("learnDone")),
        },
    }


def hint_text(station: str, misses: int, verify_state: str) -> str:
    # 解锁核验态分支：已完成前置未核验时不指去重做前置
    if verify_state == "done_unverified":
        return "这一站已经做完，去提交／核验就好，不必重做前面的步骤。"
    if verify_state == "locked":
        return "先把上一处核验完成，再来这里。"
    table = {
        "station1": [
            "看看「反馈」列：你是怎么知道结果的？",
            "对照「过程」和「反馈」两列，别把过程再抄一遍。",
            "二选一：观察液面，还是「继续倒」这句过程？",
        ],
        "station2": [
            "先问：谁在看结果？是人，还是机器自己？",
            "高亮线索：检查衣服、试探食物——都是人在获取。",
            "二选一：人获取反馈，还是机器自己检测？",
        ],
        "station3": [
            "主证据在微波炉图，不要改成直饮水图。",
            "缺的是：检测块，以及把结果送回比较的回边。",
            "计算要改成：检测到的数据与希望温度比较，再生成指令。",
        ],
        "exam": [
            "先看清题目问的是「谁在获取反馈」。",
            "作图题必须仍是微波炉含反馈图。",
            "有回边、有比较，才算补上了反馈。",
        ],
    }
    lines = table.get(station, table["exam"])
    idx = max(0, min(int(misses) - 1, len(lines) - 1))
    return lines[idx]


def public_station_bootstrap() -> dict:
    """Student-safe station config (no answers)."""
    return {
        "order": list(STATION_ORDER),
        "threeQuestions": THREE_QUESTIONS,
        "firstLearn": FIRST_LEARN,
        "s1": {
            "table": [{"id": r["id"], "event": r["event"], "process": r["process"], "demo": r["demo"]} for r in S1_TABLE],
            "feedbackOptions": [{"id": o["id"], "text": o["text"]} for o in S1_FEEDBACK_OPTIONS],
            "campusEvents": [{"id": k, "event": v["event"]} for k, v in S1_CAMPUS.items()],
            "campusProcess": S1_CAMPUS_PROCESS,
            "campusFeedback": S1_CAMPUS_FEEDBACK,
        },
        "s2": {"options": S2_OPTIONS},
        "s3": {
            "inputOptions": [
                {"id": "setpoint_temp", "text": "设定的温度期望值（希望达到的温度）"},
                {"id": "heat_time_only", "text": "只写加热时间"},
                {"id": "drink_temp", "text": "直饮水温度（错误顶替）"},
            ],
            "outputOptions": [
                {"id": "heat_or_not", "text": "微波炉加热或不加热 → 食物温度"},
                {"id": "beep_only", "text": "只发出提示音"},
            ],
            "computeOptions": [
                {"id": "compare_then_command", "text": "检测到的温度数据与期望值比较，生成指令"},
                {"id": "time_only", "text": "按选定的加热挡位和加热时间，生成指令"},
                {"id": "replace_setpoint", "text": "只用检测数据，删掉设定期望值"},
            ],
            "twoProcessOptions": [
                {"id": "detect", "text": "对食物温度进行检测"},
                {"id": "compare", "text": "对检测到的数据与期望值比较"},
                {"id": "paint", "text": "给外壳换颜色"},
            ],
            "baseImage": "locked/S3-01.png",
            "note": "S3-01 仅作无反馈底；不得当 K 回边底，也不得与 L 共用。",
        },
    }
