(function () {
  "use strict";

  var canvas = document.getElementById("game");
  var context = canvas.getContext("2d");
  var overlay = document.getElementById("screen");
  var stage = document.getElementById("stage");
  var kicker = document.getElementById("overlay-kicker");
  var title = document.getElementById("overlay-title");
  var detail = document.getElementById("overlay-copy");
  var levelStrip = document.getElementById("level-strip");
  var start = document.getElementById("start");
  var replayBtn = document.getElementById("replay-level");
  var left = document.getElementById("left");
  var center = document.getElementById("center");
  var right = document.getElementById("right");
  var boostBtn = document.getElementById("boost");
  var boostLabel = document.getElementById("boost-label");
  var modeButtons = [
    document.getElementById("mode-soft"),
    document.getElementById("mode-balanced"),
    document.getElementById("mode-agile")
  ];
  var levelLabel = document.getElementById("level");
  var lifeBox = document.getElementById("life-box");
  var lifeLabel = document.getElementById("life");
  var scoreLabel = document.getElementById("score");
  var timeLabel = document.getElementById("time");
  var roundLabel = document.getElementById("round");
  var status = document.getElementById("status");
  var mute = document.getElementById("mute");
  var learningQuiz = document.getElementById("learning-quiz");
  var learningNumber = document.getElementById("learning-question-number");
  var learningTotal = document.getElementById("learning-total");
  var learningPrompt = document.getElementById("learning-prompt");
  var learningChoices = document.getElementById("learning-answers");
  var learningButtons = [
    document.getElementById("learning-answer-a"),
    document.getElementById("learning-answer-b"),
    document.getElementById("learning-answer-c")
  ];
  var learningAward = document.getElementById("learning-award");
  var learningFeedback = document.getElementById("learning-feedback");
  var learningNext = document.getElementById("learning-next");

  var WIDTH = 1024;
  var HEIGHT = 576;
  var BOAT_HALF_WIDTH = 0.082;
  var COLORS = { safe: "#82e5c5", narrow: "#ffc56d", blocked: "#f06a6a", soft: "#e9e0be", star: "#ffe875" };

  // 三挡反馈控制器参数：学生可实时体验调节反馈灵敏度对纠偏速度与稳态的影响
  var MODES = {
    soft:     { name: "柔和", gainMul: 0.86, respMul: 0.86, note: "柔和挡：不剧烈摇晃，但抗急流较慢" },
    balanced: { name: "均衡", gainMul: 1.00, respMul: 1.00, note: "均衡挡：稳定纠偏与速度兼顾" },
    agile:    { name: "灵敏", gainMul: 1.22, respMul: 1.18, note: "灵敏挡：极速抗强流，转向更凌厉" }
  };

  // 10 关递进配置（全 10 关均经精确物理仿真校验 100% 可达）：
  // L1-2 双道基础 + 实时偏差仪；L3-5 三道+礁石+稳舵技能；L6 动态移门；L7 迷雾采样延迟；L8 漩涡+金色星灯；L9 组合技；L10 反馈大宗师
  var LEVELS = [
    {
      name: "暮色初航",
      badge: "一命入门＋偏差仪",
      desc: "每关只有 1 条命！避开暗红礁石门，宽门 +1、窄门 +2，点亮 7 盏灯晋级。",
      lanes: [-0.50, 0.50],
      duration: 26,
      target: 7,
      wide: 0.28,
      narrow: 0.175,
      steerGain: 3.9,
      maxSteer: 1.85,
      response: 7.8,
      lookAhead: 9.2,
      surge: 0.16,
      gates: [
        { at: 3.6, narrow: 1, current: 0.60 },
        { at: 7.2, narrow: 0, current: 0.85 },
        { at: 10.8, narrow: 1, blocked: [0], current: -0.90 },
        { at: 14.4, narrow: 0, current: 0.95 },
        { at: 18.0, narrow: 1, current: -0.95 },
        { at: 21.4, narrow: 0, blocked: [1], current: 1.00 },
        { at: 24.6, narrow: 1, current: -1.00 }
      ]
    },
    {
      name: "急流回弯",
      badge: "侧流纠偏＋暗礁",
      desc: "左右急流交替推偏，暗礁增多！提前 1 秒切换航道避礁并稳穿窄门（目标 9 盏）。",
      lanes: [-0.52, 0.52],
      duration: 27,
      target: 9,
      wide: 0.25,
      narrow: 0.168,
      steerGain: 4.0,
      maxSteer: 2.00,
      response: 7.6,
      lookAhead: 8.4,
      surge: 0.19,
      gates: [
        { at: 3.4, narrow: 0, current: 1.10 },
        { at: 6.6, narrow: 1, blocked: [0], current: -1.18 },
        { at: 9.8, narrow: 0, current: 1.24 },
        { at: 13.0, narrow: 1, current: -1.28 },
        { at: 16.2, narrow: 1, blocked: [0], current: 1.30 },
        { at: 19.4, narrow: 0, current: -1.34 },
        { at: 22.6, narrow: 1, blocked: [0], current: 1.36 },
        { at: 25.6, narrow: 0, current: -1.38 }
      ]
    },
    {
      name: "三道灯阵",
      badge: "解锁中道＋稳舵",
      desc: "解锁【中间航道】与【⚡ 稳舵技能（Space）】！连穿 2 门满能，开稳舵抗强流且窄门 +3（目标 11 盏）。",
      lanes: [-0.58, 0.0, 0.58],
      duration: 28,
      target: 11,
      wide: 0.235,
      narrow: 0.165,
      steerGain: 4.1,
      maxSteer: 2.20,
      response: 7.8,
      lookAhead: 8.2,
      surge: 0.20,
      boostEnabled: true,
      gates: [
        { at: 3.4, narrow: 1, blocked: [0], current: 1.02 },
        { at: 6.3, narrow: 2, blocked: [1], current: -1.15 },
        { at: 9.2, narrow: 0, blocked: [2], current: 1.24 },
        { at: 12.1, narrow: 1, blocked: [2], current: -1.30 },
        { at: 15.0, narrow: 2, blocked: [0], current: 1.34 },
        { at: 17.9, narrow: 0, blocked: [1], current: -1.38 },
        { at: 20.8, narrow: 1, blocked: [0], current: 1.40 },
        { at: 23.7, narrow: 2, blocked: [1], current: -1.42 },
        { at: 26.6, narrow: 0, blocked: [2], current: 1.44 }
      ]
    },
    {
      name: "阵风乱流",
      badge: "高节奏急流",
      desc: "狂流频繁变向！试试把顶部【反馈挡位】切到「灵敏」或开稳舵连击（目标 13 盏）。",
      lanes: [-0.60, 0.0, 0.60],
      duration: 28,
      target: 13,
      wide: 0.22,
      narrow: 0.162,
      steerGain: 4.3,
      maxSteer: 2.40,
      response: 8.0,
      lookAhead: 7.6,
      surge: 0.21,
      boostEnabled: true,
      gates: [
        { at: 3.0, narrow: 2, blocked: [0], current: -1.22 },
        { at: 5.6, narrow: 0, blocked: [1], current: 1.30 },
        { at: 8.2, narrow: 1, blocked: [2], current: -1.36 },
        { at: 10.8, narrow: 2, blocked: [1], current: 1.40 },
        { at: 13.4, narrow: 0, blocked: [2], current: -1.42 },
        { at: 16.0, narrow: 1, blocked: [0], current: 1.44 },
        { at: 18.6, narrow: 2, blocked: [0], current: -1.46 },
        { at: 21.2, narrow: 0, blocked: [1], current: 1.48 },
        { at: 23.8, narrow: 1, blocked: [2], current: -1.50 },
        { at: 26.4, narrow: 2, blocked: [1], current: 1.52 }
      ]
    },
    {
      name: "礁石峡谷",
      badge: "双礁唯一通道",
      desc: "双礁石封道登场！只留唯一窄门通道，提前切道稳穿（目标 15 盏）。",
      lanes: [-0.60, 0.0, 0.60],
      duration: 29,
      target: 15,
      wide: 0.215,
      narrow: 0.160,
      steerGain: 4.5,
      maxSteer: 2.60,
      response: 8.2,
      lookAhead: 7.3,
      surge: 0.22,
      boostEnabled: true,
      gates: [
        { at: 2.8, narrow: 1, blocked: [0], current: 1.28 },
        { at: 5.3, narrow: 2, blocked: [0, 1], current: -1.34 },
        { at: 7.8, narrow: 0, blocked: [1], current: 1.38 },
        { at: 10.3, narrow: 1, blocked: [0, 2], current: -1.42 },
        { at: 12.8, narrow: 2, blocked: [1], current: 1.46 },
        { at: 15.3, narrow: 0, blocked: [1, 2], current: -1.48 },
        { at: 17.8, narrow: 1, blocked: [2], current: 1.50 },
        { at: 20.3, narrow: 2, blocked: [0, 1], current: -1.52 },
        { at: 22.8, narrow: 0, blocked: [1], current: 1.54 },
        { at: 25.3, narrow: 1, blocked: [0, 2], current: -1.56 },
        { at: 27.7, narrow: 2, blocked: [0, 1], current: 1.58 }
      ]
    },
    {
      name: "流光移门",
      badge: "新玩法：动态移门",
      desc: "部分金色窄门会在靠近时横移换道！紧盯金色箭头预告，及时重设期望航道（目标 16 盏）。",
      lanes: [-0.60, 0.0, 0.60],
      duration: 30,
      target: 16,
      wide: 0.22,
      narrow: 0.162,
      steerGain: 4.6,
      maxSteer: 2.65,
      response: 8.3,
      lookAhead: 7.4,
      surge: 0.20,
      boostEnabled: true,
      gates: [
        { at: 3.0, narrow: 1, blocked: [0], current: 1.20 },
        { at: 5.6, narrow: 2, shiftFrom: 0, blocked: [1], current: -1.26 },
        { at: 8.2, narrow: 0, blocked: [2], current: 1.30 },
        { at: 10.8, narrow: 1, shiftFrom: 2, blocked: [0], current: -1.34 },
        { at: 13.4, narrow: 2, blocked: [0, 1], current: 1.38 },
        { at: 16.0, narrow: 0, shiftFrom: 1, blocked: [2], current: -1.40 },
        { at: 18.6, narrow: 1, blocked: [0, 2], current: 1.42 },
        { at: 21.2, narrow: 2, shiftFrom: 0, blocked: [1], current: -1.44 },
        { at: 23.8, narrow: 0, blocked: [1, 2], current: 1.46 },
        { at: 26.4, narrow: 1, shiftFrom: 2, blocked: [0], current: -1.48 },
        { at: 28.8, narrow: 2, blocked: [0, 1], current: 1.50 }
      ]
    },
    {
      name: "迷雾采样",
      badge: "新玩法：反馈延迟",
      desc: "进入白雾区后传感器采样变慢、纠偏变钝！提前预判或按 Space 开稳舵穿透迷雾（目标 15 盏）。",
      lanes: [-0.60, 0.0, 0.60],
      duration: 30,
      target: 15,
      wide: 0.225,
      narrow: 0.165,
      steerGain: 4.6,
      maxSteer: 2.68,
      response: 8.3,
      lookAhead: 7.4,
      surge: 0.19,
      boostEnabled: true,
      fog: [[8.0, 15.5], [20.0, 26.5]],
      gates: [
        { at: 3.0, narrow: 1, blocked: [0], current: 1.18 },
        { at: 5.6, narrow: 2, blocked: [1], current: -1.24 },
        { at: 8.3, narrow: 0, blocked: [2], current: 1.08 },
        { at: 11.0, narrow: 1, blocked: [0], current: -1.10 },
        { at: 13.7, narrow: 2, blocked: [1], current: 1.12 },
        { at: 16.4, narrow: 0, blocked: [1, 2], current: -1.32 },
        { at: 19.0, narrow: 1, blocked: [0, 2], current: 1.34 },
        { at: 21.6, narrow: 2, blocked: [0], current: -1.14 },
        { at: 24.3, narrow: 0, blocked: [1], current: 1.16 },
        { at: 26.9, narrow: 1, blocked: [2], current: -1.34 },
        { at: 29.0, narrow: 2, blocked: [0, 1], current: 1.36 }
      ]
    },
    {
      name: "漩涡寻星",
      badge: "新玩法：漩涡＋星灯",
      desc: "江心漩涡带来高频摇摆，水面浮现【★ 金色星灯】：撞中立刻 +2 盏并瞬满稳舵能量（目标 18 盏）！",
      lanes: [-0.60, 0.0, 0.60],
      duration: 31,
      target: 18,
      wide: 0.22,
      narrow: 0.162,
      steerGain: 4.7,
      maxSteer: 2.75,
      response: 8.4,
      lookAhead: 7.4,
      surge: 0.22,
      boostEnabled: true,
      vortex: true,
      stars: [{ at: 7.0, lane: 0 }, { at: 15.2, lane: 2 }, { at: 23.4, lane: 1 }],
      gates: [
        { at: 3.0, narrow: 1, blocked: [0], current: 1.30 },
        { at: 5.7, narrow: 0, blocked: [2], current: -1.35 },
        { at: 8.4, narrow: 2, blocked: [0, 1], current: 1.40 },
        { at: 11.1, narrow: 1, blocked: [2], current: -1.44 },
        { at: 13.8, narrow: 2, blocked: [0], current: 1.46 },
        { at: 16.5, narrow: 0, blocked: [1, 2], current: -1.48 },
        { at: 19.2, narrow: 1, blocked: [0], current: 1.50 },
        { at: 21.9, narrow: 1, blocked: [0, 2], current: -1.50 },
        { at: 24.6, narrow: 2, blocked: [1], current: 1.52 },
        { at: 27.3, narrow: 0, blocked: [1, 2], current: -1.54 },
        { at: 29.9, narrow: 2, blocked: [0, 1], current: 1.56 }
      ]
    },
    {
      name: "暗礁迷航",
      badge: "迷雾＋移门＋双礁",
      desc: "组合考验！迷雾段叠加动态移门与双礁石，善用「灵敏」挡与星灯充能抢下 19 盏灯！",
      lanes: [-0.60, 0.0, 0.60],
      duration: 32,
      target: 19,
      wide: 0.22,
      narrow: 0.164,
      steerGain: 4.8,
      maxSteer: 2.82,
      response: 8.5,
      lookAhead: 7.3,
      surge: 0.20,
      boostEnabled: true,
      fog: [[9.0, 16.5], [22.0, 28.5]],
      stars: [{ at: 6.8, lane: 2 }, { at: 18.4, lane: 0 }, { at: 29.5, lane: 1 }],
      gates: [
        { at: 2.9, narrow: 1, blocked: [0], current: 1.26 },
        { at: 5.4, narrow: 2, shiftFrom: 0, blocked: [1], current: -1.32 },
        { at: 8.0, narrow: 0, blocked: [1, 2], current: 1.34 },
        { at: 10.6, narrow: 1, blocked: [0], current: -1.12 },
        { at: 13.2, narrow: 2, shiftFrom: 1, blocked: [0], current: 1.14 },
        { at: 15.8, narrow: 0, blocked: [2], current: -1.16 },
        { at: 18.4, narrow: 0, blocked: [1, 2], current: 1.40 },
        { at: 20.9, narrow: 2, blocked: [0, 1], current: -1.42 },
        { at: 23.5, narrow: 1, shiftFrom: 2, blocked: [0], current: 1.16 },
        { at: 26.1, narrow: 0, blocked: [1], current: -1.18 },
        { at: 28.7, narrow: 1, blocked: [0, 2], current: 1.44 },
        { at: 31.1, narrow: 2, blocked: [0, 1], current: -1.46 }
      ]
    },
    {
      name: "反馈大宗师",
      badge: "终极十关巅峰",
      desc: "全机制集结！移门＋漩涡＋迷雾＋双礁石＋4 颗星灯，点亮 20 盏灯摘下「十关反馈大宗师」桂冠！",
      lanes: [-0.60, 0.0, 0.60],
      duration: 33,
      target: 20,
      wide: 0.218,
      narrow: 0.164,
      steerGain: 4.9,
      maxSteer: 2.92,
      response: 8.6,
      lookAhead: 7.2,
      surge: 0.20,
      boostEnabled: true,
      fog: [[10.5, 17.0], [23.5, 29.0]],
      vortex: true,
      stars: [{ at: 6.4, lane: 2 }, { at: 14.4, lane: 0 }, { at: 21.8, lane: 1 }, { at: 29.8, lane: 2 }],
      gates: [
        { at: 2.8, narrow: 1, blocked: [0], current: 1.28 },
        { at: 5.2, narrow: 2, blocked: [0, 1], current: -1.34 },
        { at: 7.6, narrow: 0, shiftFrom: 2, blocked: [1], current: 1.38 },
        { at: 10.0, narrow: 1, blocked: [0, 2], current: -1.40 },
        { at: 12.5, narrow: 2, blocked: [1], current: 1.16 },
        { at: 15.0, narrow: 0, shiftFrom: 1, blocked: [2], current: -1.18 },
        { at: 17.5, narrow: 1, blocked: [0, 2], current: 1.42 },
        { at: 19.9, narrow: 2, blocked: [0, 1], current: -1.44 },
        { at: 22.3, narrow: 1, blocked: [0], current: 1.46 },
        { at: 24.8, narrow: 0, shiftFrom: 2, blocked: [1], current: -1.18 },
        { at: 27.3, narrow: 1, blocked: [0, 2], current: 1.20 },
        { at: 29.8, narrow: 2, blocked: [0, 1], current: 1.48 },
        { at: 32.1, narrow: 0, blocked: [1, 2], current: -1.50 }
      ]
    }
  ];

  // 8 道本课核心重难点题库（撞礁后轮换抽题 + Fisher-Yates 随机打乱全部 3 个选项，答对才解锁重开）
  var RESCUE_BANK = [
    {
      tag: "重点 · 认识反馈",
      prompt: "倒牛奶时，人能刚好在刻度线停住，其中属于「获取反馈」的是哪一步？",
      options: [
        "观察杯子里液面高度的变化",
        "把牛奶壶提得更高一点",
        "换一个颜色更鲜艳的杯子"
      ],
      answer: 0,
      hint: "想一想：哪一步是在「看当前已经产生的效果」？",
      reason: "正确！通过眼睛观察液面高度变化，就是获取关于倒奶结果的「反馈」，再决定停不停手。"
    },
    {
      tag: "难点 · 人与设备获取反馈",
      prompt: "普通洗衣机定时停了但袖口仍有泥点，爸爸检查后重洗了一遍。谁在获取反馈？",
      options: [
        "爸爸（人）通过检查衣物获取反馈",
        "洗衣机响铃时自己发现袖口没洗净",
        "水龙头自己检测到衣服还很脏"
      ],
      answer: 0,
      hint: "回想值日室线索：洗衣机停转时它自己知道洗干净了吗？",
      reason: "正确！普通定时洗衣机自己看不见洗净效果，是靠人检查衣物获取反馈后再调整的。"
    },
    {
      tag: "重点 · 让设备自己知效果",
      prompt: "想让普通定时微波炉自己知道食物有没有热透，最关键要给它加装什么？",
      options: [
        "检测食物温度的传感器装置",
        "声音更响亮的倒计时蜂鸣器",
        "更炫酷的彩色指示灯外壳"
      ],
      answer: 0,
      hint: "单靠声音大或外观亮，机器能知道饭盒中心到底多少度吗？",
      reason: "正确！加装温度检测装置后，微波炉就能自己测出食物温度数据，真正「知道效果」。"
    },
    {
      tag: "核心难点 · 含反馈过程图",
      prompt: "和无反馈微波炉相比，具备反馈的微波炉工作过程多出了哪两个关键环节？",
      options: [
        "检测食物温度 + 把检测数据与期望值比较",
        "把定时旋钮拧更大 + 提高转盘转速",
        "增加加热功率 + 延长蜂鸣器响铃时间"
      ],
      answer: 0,
      hint: "对照热餐台流程图：多出的两步一个负责「测结果」，一个负责「和目标比一比」。",
      reason: "正确！具备反馈的控制系统比开环多出了「检测」与「比较」两个核心过程。"
    },
    {
      tag: "核心难点 · 设定值与检测值",
      prompt: "给微波炉加上反馈回边后，输入端应该怎样处理「设定的温度阈值」和「检测温度」？",
      options: [
        "同时保留温度阈值和检测数据，供计算环节比较",
        "用检测到的温度直接删掉并替代原来的温度阈值",
        "只保留定时秒数，把检测温度直接丢弃"
      ],
      answer: 0,
      hint: "如果删掉了设定目标（阈值），控制器拿检测温度去和谁比较呢？",
      reason: "正确！设定值是「期望效果」，检测值是「实际效果」，必须同时保留才能比较出偏差。"
    },
    {
      tag: "核心难点 · 反馈回边作用",
      prompt: "在含反馈微波炉示意图中，从输出端连回输入／计算侧的「回边」有什么作用？",
      options: [
        "把检测到的结果信息传回控制侧，作为调整依据",
        "只是用来连接电源，给微波炉提供更高电压",
        "为了让流程图看起来更对称美观，没有实际作用"
      ],
      answer: 0,
      hint: "检测出食物温度后，如果不把这条信息送回去，控制器能知道吗？",
      reason: "正确！回边把「结果检测信息」送回输入／计算端，形成闭环，机器才能依据结果调整指令。"
    },
    {
      tag: "重点 · 比较与生成指令",
      prompt: "含反馈微波炉设定目标 60℃，当检测到饭盒实际温度已达 65℃ 时，控制器会发出什么指令？",
      options: [
        "发出「不加热／停止加热」指令，防止过热",
        "继续全力加热直到把饭盒烤焦",
        "把设定目标自动改成 100℃ 继续加热"
      ],
      answer: 0,
      hint: "实际温度 65℃ 已经达到并超过期望 60℃ 了，还需要继续加热吗？",
      reason: "正确！比较发现检测温度 ≥ 设定阈值，控制器立刻生成「不加热」指令，精准控温防过热。"
    },
    {
      tag: "难点 · 闭环迁移应用",
      prompt: "在《纸船抢灯》中，纸船被急流推偏后，控制器必须先做什么才能决定往左还是往右划？",
      options: [
        "检测当前实际船位，并与目标航道位置比较",
        "不看船在哪里，固定每隔 1 秒往左划一次",
        "把纸船的船帆涂成金色就能自动直线航行"
      ],
      answer: 0,
      hint: "看看水道顶部的偏差仪，绿色目标点和金色船位点在做什么？",
      reason: "正确！先检测实际船位、再与目标航道比较得出偏差方向，才能送出准确的纠偏指令。"
    }
  ];

  var levelIndex = 0;
  var maxClearedLevel = 0;
  var starsByLevel = {};
  var controllerMode = "balanced";
  var playing = false;
  var lives = 1;
  var reefCrashed = false;
  var reefHits = 0;
  var rescueAnswered = 0;
  var rescueCursor = 0;
  var quizMode = "none"; // "none" | "post_level" | "reef_rescue"
  var elapsed = 0;
  var timestamp = null;
  var score = 0;
  var totalLights = 0;
  var streak = 0;
  var best = 0;
  var crossed = 0;
  var chosen = 0;
  var boat = { x: -0.50, velocity: 0 };
  var sensedX = -0.50;
  var senseTimer = 0;
  var boostCharge = 0;       // 0..2
  var boostTimer = 0;        // seconds remaining when active
  var starCollected = {};
  var starPopup = null;
  var result = null;
  var shake = 0;
  var trail = [];
  var lastWake = 0;
  var audio = null;
  var muted = false;
  var roundsStarted = 0;
  var quizCompleted = false;
  var choiceChangedAt = 0;
  var observedDrift = [];
  var questions = [];
  var questionIndex = 0;
  var learningScore = 0;
  var answered = false;

  canvas.width = WIDTH;
  canvas.height = HEIGHT;

  function curLevel() { return LEVELS[levelIndex]; }
  function clamp(value, low, high) { return Math.max(low, Math.min(high, value)); }
  function setText(node, text) { if (node && node.textContent !== text) node.textContent = text; }

  function setOverlay(visible) {
    if (visible) overlay.removeAttribute("hidden");
    else overlay.setAttribute("hidden", "");
  }

  function isBlocked(gate, lane) {
    return !!(gate.blocked && gate.blocked.indexOf(lane) !== -1);
  }

  function inFog(time) {
    var fogs = curLevel().fog;
    if (!fogs || !fogs.length) return false;
    for (var i = 0; i < fogs.length; i += 1) {
      if (time >= fogs[i][0] && time <= fogs[i][1]) return true;
    }
    return false;
  }

  function countStarsTotal() {
    var sum = 0;
    for (var k in starsByLevel) {
      if (Object.prototype.hasOwnProperty.call(starsByLevel, k)) sum += starsByLevel[k];
    }
    return sum;
  }

  function calcLevelStars(lv, pts) {
    if (pts < lv.target) return 0;
    if (pts >= lv.target + 5) return 3;
    if (pts >= lv.target + 2) return 2;
    return 1;
  }

  function renderLevelStrip() {
    if (!levelStrip) return;
    levelStrip.innerHTML = "";
    var maxUnlocked = Math.min(LEVELS.length - 1, maxClearedLevel);
    for (var i = 0; i < LEVELS.length; i += 1) {
      (function (idx) {
        var btn = document.createElement("button");
        btn.type = "button";
        var st = starsByLevel[idx] || 0;
        var locked = idx > maxUnlocked;
        btn.className = "lvl-chip" + (idx === levelIndex ? " current" : "") + (st > 0 ? " cleared" : "");
        btn.disabled = locked;
        btn.title = "第 " + (idx + 1) + " 关：" + LEVELS[idx].name + (locked ? "（先通关前一关解锁）" : "（点击切换）");
        var starStr = st > 0 ? ("★★★".slice(0, st)) : (locked ? "🔒" : "·");
        btn.innerHTML = "<span>" + (idx + 1) + "</span><span class=\"lvl-stars\">" + starStr + "</span>";
        btn.addEventListener("click", function () {
          if (locked || !learningQuiz.hidden) return;
          levelIndex = idx;
          var lv = curLevel();
          setText(kicker, "第 " + (idx + 1) + " / " + LEVELS.length + " 关 · " + lv.name + "（" + lv.badge + "）");
          setText(title, "目标点亮 " + lv.target + " 盏灯");
          setText(detail, lv.desc);
          setText(start, "开始第 " + (idx + 1) + " 关");
          start.setAttribute("data-next-level", String(idx));
          if (replayBtn) replayBtn.hidden = true;
          setText(levelLabel, (idx + 1) + " / " + LEVELS.length);
          setText(scoreLabel, "0 / " + lv.target);
          setText(timeLabel, lv.duration + " 秒");
          setText(roundLabel, "1 / " + lv.gates.length);
          renderLevelStrip();
        });
        levelStrip.appendChild(btn);
      })(i);
    }
  }

  function setMode(mode) {
    if (!MODES[mode]) return;
    controllerMode = mode;
    modeButtons.forEach(function (btn) {
      if (!btn) return;
      btn.setAttribute("aria-pressed", String(btn.getAttribute("data-mode") === mode));
    });
    if (playing) {
      setText(status, "已切换为" + MODES[mode].note + "！");
    }
  }

  function activateBoost() {
    var lv = curLevel();
    if (!playing || !lv.boostEnabled || boostTimer > 0 || boostCharge < 2) return;
    boostCharge = 0;
    boostTimer = 3.5;
    tone(587.33, 0);
    tone(880.0, 0.06);
    tone(1174.66, 0.12);
    updateControls();
  }

  function choose(lane) {
    if (!playing) return;
    var lanes = curLevel().lanes;
    if (lane < 0 || lane >= lanes.length) return;
    if (chosen !== lane) choiceChangedAt = elapsed;
    chosen = lane;
    updateControls();
  }

  function updateControls() {
    var lv = curLevel();
    var threeLanes = lv.lanes.length === 3;
    left.disabled = !playing;
    right.disabled = !playing;
    if (center) {
      center.hidden = !threeLanes;
      center.disabled = !playing || !threeLanes;
      center.setAttribute("aria-pressed", String(playing && threeLanes && chosen === 1));
    }
    left.setAttribute("aria-pressed", String(playing && chosen === 0));
    right.setAttribute("aria-pressed", String(playing && chosen === (threeLanes ? 2 : 1)));

    if (boostBtn) {
      var hasBoost = !!lv.boostEnabled;
      boostBtn.hidden = !hasBoost;
      if (hasBoost) {
        var ready = playing && boostTimer <= 0 && boostCharge >= 2;
        var active = playing && boostTimer > 0;
        boostBtn.disabled = !ready;
        boostBtn.classList.toggle("ready", ready);
        boostBtn.classList.toggle("active", active);
        if (active) {
          setText(boostLabel, "稳舵生效 " + boostTimer.toFixed(1) + "s");
        } else if (ready) {
          setText(boostLabel, "开启稳舵闭环!");
        } else {
          setText(boostLabel, "稳舵蓄能 " + boostCharge + "/2");
        }
      }
    }
  }

  function setupAudio() {
    if (muted) return;
    var Audio = window.AudioContext || window.webkitAudioContext;
    if (!Audio) return;
    try {
      if (!audio) audio = new Audio();
      if (audio.state === "suspended" && audio.resume) audio.resume().catch(function () {});
    } catch (error) {
      audio = null;
    }
  }

  function tone(frequency, offset, type) {
    if (!audio || muted || audio.state !== "running") return;
    var time = audio.currentTime + offset;
    var note = audio.createOscillator();
    var volume = audio.createGain();
    note.type = type || "sine";
    note.frequency.value = frequency;
    volume.gain.setValueAtTime(0.001, time);
    volume.gain.exponentialRampToValueAtTime(0.07, time + 0.02);
    volume.gain.exponentialRampToValueAtTime(0.001, time + 0.26);
    note.connect(volume);
    volume.connect(audio.destination);
    note.start(time);
    note.stop(time + 0.28);
  }

  function updateLifeUI() {
    setText(lifeLabel, (lives > 0 ? "♥ " : "♡ ") + lives + "/1");
    if (lifeBox) lifeBox.classList.toggle("dead", lives <= 0);
  }

  function startLevel(idx) {
    if (playing) return;
    if (typeof idx === "number") levelIndex = clamp(idx, 0, LEVELS.length - 1);
    var lv = curLevel();
    setupAudio();
    playing = true;
    lives = 1;
    reefCrashed = false;
    quizMode = "none";
    updateLifeUI();
    elapsed = 0;
    timestamp = null;
    score = 0;
    streak = 0;
    best = 0;
    crossed = 0;
    chosen = lv.lanes.length === 3 ? 1 : 0;
    choiceChangedAt = 0;
    observedDrift = [null, null];
    boostCharge = lv.boostEnabled ? 1 : 0; // 开局赠 1 格蓄能，过 1 门即满能体验稳舵
    boostTimer = 0;
    starCollected = {};
    starPopup = null;
    roundsStarted += 1;
    learningQuiz.hidden = true;
    learningNext.hidden = true;
    if (replayBtn) replayBtn.hidden = true;
    overlay.classList.remove("quiz-round");
    overlay.classList.remove("reef-crash");
    stage.classList.remove("has-learning-quiz");
    boat = { x: lv.lanes[chosen], velocity: 0 };
    sensedX = boat.x;
    senseTimer = 0;
    result = null;
    shake = 0;
    trail = [];
    lastWake = 0;
    setOverlay(false);
    updateControls();
    (lv.lanes.length === 3 && center ? center : left).focus();
    updateReadout();
    draw();
    window.requestAnimationFrame(frame);
  }

  function reportProgress() {
    if (!window.parent || window.parent === window) return;
    try {
      window.parent.postMessage({
        type: "g6l11:reward_progress",
        progress: {
          level: levelIndex + 1,
          totalLevels: LEVELS.length,
          maxClearedLevel: maxClearedLevel,
          starsTotal: countStarsTotal(),
          gate: crossed,
          score: score,
          totalLights: totalLights,
          quizScore: learningScore,
          quizCompleted: quizCompleted,
          reefHits: reefHits,
          rescueAnswered: rescueAnswered,
          completed: maxClearedLevel >= LEVELS.length
        }
      }, window.location.origin);
    } catch (_e) {}
  }

  function shuffleRescueItem(item) {
    var pairs = item.options.map(function (txt, idx) {
      return { text: txt, isRight: idx === item.answer };
    });
    for (var i = pairs.length - 1; i > 0; i -= 1) {
      var j = Math.floor(Math.random() * (i + 1));
      var tmp = pairs[i];
      pairs[i] = pairs[j];
      pairs[j] = tmp;
    }
    var newAns = 0;
    var opts = pairs.map(function (p, idx) {
      if (p.isRight) newAns = idx;
      return p.text;
    });
    return {
      tag: item.tag,
      prompt: item.prompt,
      options: opts,
      answer: newAns,
      hint: item.hint,
      reason: item.reason
    };
  }

  function triggerReefCrash() {
    var lv = curLevel();
    playing = false;
    lives = 0;
    reefCrashed = true;
    reefHits += 1;
    boostTimer = 0;
    updateLifeUI();
    updateControls();
    tone(185, 0, "sawtooth");
    tone(138.59, 0.12, "sawtooth");

    setText(kicker, "触礁停船 · 生命 0 / 1（一命模式）");
    setText(title, "撞上暗红礁石！答对重难点题即可修船重开");
    setText(detail, "第 " + (levelIndex + 1) + " 关「" + lv.name + "」纸船受损停航。请先答对下方 1 道本课重难点题，即可解锁重新开始！");
    setText(start, "修船重玩第 " + (levelIndex + 1) + " 关");
    start.setAttribute("data-next-level", String(levelIndex));
    start.disabled = true;
    if (replayBtn) {
      replayBtn.hidden = true;
      replayBtn.disabled = true;
    }
    overlay.classList.add("reef-crash");
    overlay.classList.add("quiz-round");
    stage.classList.add("has-learning-quiz");

    quizMode = "reef_rescue";
    var raw = RESCUE_BANK[rescueCursor % RESCUE_BANK.length];
    rescueCursor += 1;
    questions = [shuffleRescueItem(raw)];
    questionIndex = 0;
    learningQuiz.hidden = false;
    showLearningQuestion();
    setOverlay(true);
    reportProgress();
  }

  function finishGame() {
    var lv = curLevel();
    var cleared = score >= lv.target;
    var isFinal = levelIndex >= LEVELS.length - 1;
    playing = false;
    boostTimer = 0;
    overlay.classList.remove("reef-crash");
    updateControls();
    setText(timeLabel, "0 秒");

    if (cleared) {
      if (levelIndex + 1 > maxClearedLevel) maxClearedLevel = levelIndex + 1;
      var earnedStars = calcLevelStars(lv, score);
      if (!starsByLevel[levelIndex] || earnedStars > starsByLevel[levelIndex]) {
        starsByLevel[levelIndex] = earnedStars;
      }
      totalLights += score;
      tone(523.25, 0);
      tone(659.25, 0.09);
      tone(783.99, 0.18);
      if (isFinal) {
        tone(1046.5, 0.27);
        setText(kicker, "全部 10 关通关！荣膺十关反馈大宗师");
        setText(title, "本关 " + score + " 盏灯 · 累计 " + countStarsTotal() + " / 30 ★");
        setText(detail, "穿过 " + crossed + " / " + lv.gates.length + " 道灯门" + (best > 1 ? " · 最长连击 " + best : "") + " · 累计点亮 " + totalLights + " 盏灯！可点下方关号重刷三星。");
        setText(start, "从第 1 关再挑战");
        start.setAttribute("data-next-level", "0");
      } else {
        setText(kicker, "第 " + (levelIndex + 1) + " / " + LEVELS.length + " 关通关！获得 " + "★★★".slice(0, earnedStars));
        setText(title, "点亮 " + score + " 盏灯（目标 " + lv.target + "）");
        var nextLv = LEVELS[levelIndex + 1];
        setText(detail, "下一关「" + nextLv.name + " · " + nextLv.badge + "」：" + nextLv.desc);
        setText(start, "进入第 " + (levelIndex + 2) + " 关");
        start.setAttribute("data-next-level", String(levelIndex + 1));
      }
      if (replayBtn) replayBtn.hidden = false;
    } else {
      setText(kicker, "第 " + (levelIndex + 1) + " / " + LEVELS.length + " 关未达目标");
      setText(title, "点亮了 " + score + " / " + lv.target + " 盏灯");
      var tip = lv.fog ? "迷雾段采样变慢，记得提前切道或按 Space 开稳舵穿透迷雾！" : "水流推偏时反馈纠偏需要时间，可切换「灵敏」挡或提前一步换道！";
      setText(detail, "通过 " + crossed + " 道灯门。" + tip);
      setText(start, "重玩第 " + (levelIndex + 1) + " 关");
      start.setAttribute("data-next-level", String(levelIndex));
      if (replayBtn) replayBtn.hidden = true;
    }
    renderLevelStrip();
    reportProgress();
    setOverlay(true);
    if (!quizCompleted) {
      showLearningQuestions();
    } else {
      start.disabled = false;
      if (replayBtn) replayBtn.disabled = false;
      start.focus();
    }
  }

  function observeDrift(current) {
    var lanes = curLevel().lanes;
    var displacement = boat.x - lanes[chosen];
    if (elapsed - choiceChangedAt < 0.8 || Math.abs(current) < 0.18 || current * displacement <= 0) return;
    var distance = Math.abs(displacement);
    if (distance < 0.035 || distance > 0.25) return;
    var side = displacement < 0 ? 0 : 1;
    if (!observedDrift[side] || distance > observedDrift[side].distance) {
      observedDrift[side] = { side: side, lane: chosen, distance: distance };
    }
  }

  function shuffleQuizItem(item) {
    if (Math.random() < 0.5) {
      return {
        prompt: item.prompt,
        options: [item.options[1], item.options[0]],
        answer: 1 - item.answer,
        reason: item.reason,
        hint: item.hint
      };
    }
    return item;
  }

  function makeQuestions() {
    var replay = roundsStarted % 2 === 0;
    var drift = observedDrift[replay ? 0 : 1] || observedDrift[replay ? 1 : 0];
    var side = drift ? drift.side : (replay ? 0 : 1);
    var position = side === 0 ? "左侧" : "右侧";
    var correction = side === 0 ? "右" : "左";
    var gate = "目标灯门";
    var situation = (drift ? "这一局" : "假设下一段") + "选了" + gate + "，实测船位偏在目标的" + position + "。";
    return [
      shuffleQuizItem({
        prompt: situation + "哪一项是纸船获得的反馈信息？",
        options: ["检测到的船位偏在目标的" + position, "玩家选中" + gate + "作为目标"],
        answer: 0,
        reason: "玩家选门给纸船设定了目标。系统检测到实际船位，在这一步取得了关于结果的反馈。",
        hint: "回想两条信息从哪里来。哪一条来自对实际船位的检测？"
      }),
      shuffleQuizItem({
        prompt: situation + "比较实际船位与目标后，该给船桨哪条指令？",
        options: ["往左划", "往右划"],
        answer: 1 - side,
        reason: "实际船位在目标的" + position + "。控制器比较两个位置，送出往" + correction + "划的指令。",
        hint: "看清纸船现在偏在哪一边，再判断哪边能划回目标。"
      }),
      shuffleQuizItem({
        prompt: "水流还在推着纸船。刚划过一下后，怎么知道要不要继续纠偏？",
        options: ["把刚才的划桨指令再发一遍", "再测当前船位，传回控制器比较"],
        answer: 1,
        reason: "划桨和水流都会改变船位。把新的实测位置送回控制器，与目标比较后才能决定下一步。",
        hint: "纸船动过以后，想想还需要把哪条新的信息送回去。"
      })
    ];
  }

  function showLearningQuestions() {
    quizMode = "post_level";
    questions = makeQuestions();
    questionIndex = 0;
    learningScore = 0;
    learningQuiz.hidden = false;
    start.disabled = true;
    if (replayBtn) replayBtn.disabled = true;
    overlay.classList.add("quiz-round");
    stage.classList.add("has-learning-quiz");
    showLearningQuestion();
  }

  function showLearningQuestion() {
    var question = questions[questionIndex];
    answered = false;
    learningAward.hidden = true;
    learningNext.hidden = true;
    learningChoices.hidden = false;
    learningFeedback.classList.remove("is-error");
    if (quizMode === "reef_rescue") {
      setText(learningNumber, "触礁修船答题 · " + (question.tag || "本课重难点"));
      setText(learningTotal, "答对即可解锁重玩");
    } else {
      setText(learningNumber, "抢灯小问答 " + (questionIndex + 1) + " / " + questions.length);
      setText(learningTotal, "本局学习积分 " + learningScore + " / " + questions.length);
    }
    setText(learningPrompt, question.prompt);
    setText(learningFeedback, "");
    learningButtons.forEach(function (button, index) {
      if (!button) return;
      if (index < question.options.length) {
        button.hidden = false;
        button.disabled = false;
        setText(button, question.options[index]);
      } else {
        button.hidden = true;
        button.disabled = true;
      }
    });
    learningPrompt.focus();
  }

  function answerLearningQuestion(index) {
    var question = questions[questionIndex];
    if (playing || learningQuiz.hidden || answered || !question) return;
    if (question.answer !== index) {
      learningFeedback.classList.add("is-error");
      setText(learningFeedback, "还没答对，请再想想：" + question.hint);
      learningQuiz.classList.remove("shake-quiz");
      void learningQuiz.offsetWidth;
      learningQuiz.classList.add("shake-quiz");
      tone(220, 0, "triangle");
      return;
    }
    answered = true;
    learningFeedback.classList.remove("is-error");
    learningChoices.hidden = true;
    learningButtons.forEach(function (button) { if (button) button.disabled = true; });
    learningAward.hidden = false;
    setText(learningFeedback, question.reason);
    if (quizMode === "reef_rescue") {
      rescueAnswered += 1;
      setText(learningAward, "✓ 重难点答对！纸船已修好，现在可以重新出发！");
      setText(learningTotal, "修船完成 · 已解锁重开");
      learningNext.hidden = true;
      start.disabled = false;
      start.focus();
      reportProgress();
    } else {
      learningScore += 1;
      setText(learningAward, "本局学习积分 +1");
      setText(learningTotal, "本局学习积分 " + learningScore + " / " + questions.length);
      learningNext.hidden = questionIndex + 1 >= questions.length;
      if (learningNext.hidden) {
        quizCompleted = true;
        start.disabled = false;
        if (replayBtn) replayBtn.disabled = false;
        reportProgress();
      }
      (learningNext.hidden ? start : learningNext).focus();
    }
    tone(783.99, 0);
    tone(1046.5, 0.075);
  }

  function nextLearningQuestion() {
    if (!answered || questionIndex + 1 >= questions.length) return;
    questionIndex += 1;
    showLearningQuestion();
  }

  function halfOpening(gate, lane) {
    var lv = curLevel();
    return lane === gate.narrow ? lv.narrow : lv.wide;
  }

  function nearestLaneIndex(x) {
    var lanes = curLevel().lanes;
    var bestIdx = 0;
    var bestDist = Math.abs(x - lanes[0]);
    for (var i = 1; i < lanes.length; i += 1) {
      var d = Math.abs(x - lanes[i]);
      if (d < bestDist) {
        bestDist = d;
        bestIdx = i;
      }
    }
    return bestIdx;
  }

  function cross(gate, x) {
    var lv = curLevel();
    var lanes = lv.lanes;
    var lane = nearestLaneIndex(x);
    var blocked = isBlocked(gate, lane);
    var distance = Math.abs(x - lanes[lane]);
    var opening = halfOpening(gate, lane);
    var points = 0;
    if (!blocked && distance + BOAT_HALF_WIDTH <= opening) {
      points = lane === gate.narrow ? (boostTimer > 0 ? 3 : 2) : 1;
    }
    if (points) {
      score += points;
      crossed += 1;
      streak += 1;
      best = Math.max(best, streak);
      if (lv.boostEnabled && boostTimer <= 0 && boostCharge < 2) {
        boostCharge += 1;
      }
      tone(points >= 2 ? 659.25 : 523.25, 0);
      tone(points >= 3 ? 1174.66 : (points === 2 ? 987.77 : 783.99), 0.085);
    } else {
      streak = 0;
      shake = blocked ? 0.35 : 0.2;
      tone(196, 0, "sawtooth");
    }
    result = { at: gate.at, lane: lane, points: points, streak: streak, hitRock: blocked, boosted: points === 3 };
    if (blocked) {
      triggerReefCrash();
      return;
    }
    updateControls();
  }

  function nextGate() {
    var gates = curLevel().gates;
    for (var i = 0; i < gates.length; i += 1) {
      if (gates[i].at > elapsed) return gates[i];
    }
    return null;
  }

  function waterPush(time) {
    var lv = curLevel();
    var push = Math.sin(time * (1.25 + levelIndex * 0.16)) * (lv.surge || 0.20);
    if (lv.vortex) {
      push += Math.sin(time * 2.9) * 0.16;
    }
    lv.gates.forEach(function (gate) {
      var p = (time - gate.at + 2.35) / 1.90;
      if (p > 0 && p < 1) push += gate.current * Math.sin(Math.PI * p);
    });
    return push;
  }

  function step(dt) {
    var lv = curLevel();
    var mode = MODES[controllerMode] || MODES.balanced;
    var priorTime = elapsed;
    var priorX = boat.x;
    elapsed = Math.min(lv.duration, elapsed + dt);
    if (shake > 0) shake = Math.max(0, shake - dt);
    if (boostTimer > 0) {
      boostTimer = Math.max(0, boostTimer - dt);
      if (boostTimer === 0) updateControls();
    }

    var fogNow = inFog(elapsed) && boostTimer <= 0;
    if (fogNow) {
      senseTimer += dt;
      if (senseTimer >= 0.12) {
        sensedX = boat.x;
        senseTimer = 0;
      }
    } else {
      sensedX = boat.x;
      senseTimer = 0;
    }

    var targetX = lv.lanes[chosen];
    var error = targetX - sensedX;
    var boostGainMul = boostTimer > 0 ? 1.75 : 1.0;
    var boostMaxMul = boostTimer > 0 ? 1.45 : 1.0;
    var fogGainMul = fogNow ? 0.92 : 1.0;
    var fogRespMul = fogNow ? 0.90 : 1.0;

    var effGain = lv.steerGain * mode.gainMul * boostGainMul * fogGainMul;
    var effMax = lv.maxSteer * mode.gainMul * boostMaxMul;
    var steering = clamp(error * effGain, -effMax, effMax);
    var current = waterPush(elapsed);
    var effResp = lv.response * mode.respMul * (boostTimer > 0 ? 1.25 : 1.0) * fogRespMul;

    boat.velocity += (steering + current - boat.velocity) * Math.min(1, effResp * dt);
    boat.x = clamp(boat.x + boat.velocity * dt, -0.94, 0.94);
    observeDrift(current);

    // 判定灯门
    for (var gi = 0; gi < lv.gates.length; gi += 1) {
      var gate = lv.gates[gi];
      if (gate.at > priorTime && gate.at <= elapsed) {
        var fraction = (gate.at - priorTime) / (elapsed - priorTime);
        cross(gate, priorX + (boat.x - priorX) * fraction);
        if (!playing) return;
      }
    }

    // 判定金色星灯（+2 盏 & 瞬满稳舵能量）
    if (lv.stars && lv.stars.length) {
      for (var si = 0; si < lv.stars.length; si += 1) {
        if (starCollected[si]) continue;
        var st = lv.stars[si];
        if (Math.abs(elapsed - st.at) <= 0.24) {
          var sx = lv.lanes[st.lane];
          if (Math.abs(boat.x - sx) <= 0.22) {
            starCollected[si] = true;
            score += 2;
            if (lv.boostEnabled && boostTimer <= 0) boostCharge = 2;
            starPopup = { at: elapsed, x: sx, text: "★ +2 满能!" };
            tone(880, 0);
            tone(1318.5, 0.06);
            updateControls();
          }
        }
      }
    }

    if (elapsed - lastWake >= 0.06) {
      trail.push({ x: boat.x, time: elapsed, boosted: boostTimer > 0 });
      lastWake = elapsed;
    }
    if (trail.length && elapsed - trail[0].time > 1.0) trail.shift();
  }

  function laneName(laneIdx) {
    var count = curLevel().lanes.length;
    if (count === 3) return ["左", "中", "右"][laneIdx] || "中";
    return laneIdx === 0 ? "左" : "右";
  }

  function updateReadout() {
    var lv = curLevel();
    var next = nextGate();
    setText(levelLabel, (levelIndex + 1) + " / " + LEVELS.length);
    setText(scoreLabel, score + " / " + lv.target);
    setText(timeLabel, Math.ceil(lv.duration - elapsed) + " 秒");
    setText(roundLabel, next ? (lv.gates.indexOf(next) + 1) + " / " + lv.gates.length : lv.gates.length + " / " + lv.gates.length);
    if (boostTimer > 0) updateControls();

    if (starPopup && elapsed - starPopup.at < 1.1) {
      setText(status, "★ 捕获金色星灯！+2 盏灯，稳舵技能已蓄满（按 Space 开启）！");
      return;
    }
    if (result && elapsed - result.at < 1.35) {
      if (result.points) {
        var message = result.boosted ? "⚡ 稳舵穿窄门，狂亮 3 盏灯！" : (result.points === 2 ? "窄门穿过，两盏灯亮了！" : "宽门穿过，点亮一盏！");
        if (result.streak > 1) message += " 连续 " + result.streak + " 道";
        setText(status, message);
      } else if (result.hitRock) {
        setText(status, "撞到礁石封道了！提前换到亮灯航道。");
      } else {
        setText(status, "水流推偏擦边了，提前切换或调高反馈挡位！");
      }
      return;
    }

    if (inFog(elapsed) && boostTimer <= 0) {
      setText(status, "[迷雾采样区] 传感器变慢，反馈有延迟！提前切道或按 Space 开稳舵穿透！");
      return;
    }
    if (next && typeof next.shiftFrom === "number" && next.at - elapsed < 3.4 && next.at - elapsed > 1.8) {
      setText(status, "✨ 移位灯门！窄门正在移向「" + laneName(next.narrow) + "道」，及时更新目标！");
      return;
    }

    var current = waterPush(elapsed);
    var offset = lv.lanes[chosen] - boat.x;
    if (Math.abs(current) > 0.22) {
      var direction = current > 0 ? "右" : "左";
      var strength = Math.abs(current) > 1.0 ? "强流" : "侧流";
      var correction = Math.abs(offset) > 0.018 ? "，闭环向" + (offset > 0 ? "右" : "左") + "纠偏" : "";
      setText(status, strength + "向" + direction + correction + "（当前：" + MODES[controllerMode].name + "挡）。");
    } else if (next) {
      setText(status, "第 " + (levelIndex + 1) + " 关「" + lv.name + "」：窄门在" + laneName(next.narrow) + "道（+2）。");
    } else {
      setText(status, "最后一道灯门已过，准备靠岸！");
    }
  }

  function frame(now) {
    if (!playing) return;
    if (timestamp === null) timestamp = now;
    var remaining = Math.min(0.25, Math.max(0, (now - timestamp) / 1000));
    timestamp = now;
    if (!document.hidden) {
      while (remaining > 0.00001 && elapsed < curLevel().duration && playing) {
        var slice = Math.min(remaining, 1 / 60);
        step(slice);
        remaining -= slice;
      }
    }
    if (!playing) {
      draw();
      return;
    }
    updateReadout();
    draw();
    if (elapsed >= curLevel().duration) finishGame();
    else window.requestAnimationFrame(frame);
  }

  function project(lateral, depth) {
    var d = Math.pow(clamp(depth, 0, 1.3), 1.75);
    return {
      x: WIDTH * 0.5 + lateral * (100 + d * 297),
      y: HEIGHT * (0.28 + d * 0.48),
      scale: 0.37 + d * 0.63
    };
  }

  function oval(x, y, width, height, color) {
    context.save();
    context.translate(x, y);
    context.scale(width, height);
    context.beginPath();
    context.arc(0, 0, 1, 0, Math.PI * 2);
    context.fillStyle = color;
    context.fill();
    context.restore();
  }

  function path(points, fill) {
    context.beginPath();
    context.moveTo(points[0][0], points[0][1]);
    for (var index = 1; index < points.length; index += 1) {
      context.lineTo(points[index][0], points[index][1]);
    }
    context.closePath();
    context.fillStyle = fill;
    context.fill();
  }

  function stroke(points, color, thickness) {
    context.beginPath();
    context.moveTo(points[0][0], points[0][1]);
    for (var index = 1; index < points.length; index += 1) {
      context.lineTo(points[index][0], points[index][1]);
    }
    context.strokeStyle = color;
    context.lineWidth = thickness;
    context.stroke();
  }

  /* 创新可视化：Canvas 顶部「实时闭环反馈偏差仪」 */
  function drawFeedbackHUD() {
    var lv = curLevel();
    var bx = 242;
    var by = 14;
    var bw = 540;
    var bh = 44;
    context.save();
    context.fillStyle = "rgba(12, 26, 40, 0.78)";
    context.strokeStyle = boostTimer > 0 ? "#ffe07d" : (inFog(elapsed) ? "#99d6e8" : "rgba(130, 229, 197, 0.48)");
    context.lineWidth = boostTimer > 0 ? 2.2 : 1.3;
    context.beginPath();
    context.roundRect ? context.roundRect(bx, by, bw, bh, 12) : context.rect(bx, by, bw, bh);
    context.fill();
    context.stroke();

    // 轨道线
    var tx1 = bx + 110;
    var tx2 = bx + bw - 110;
    var ty = by + 24;
    var mapX = function (v) { return (tx1 + tx2) * 0.5 + (v / 0.85) * ((tx2 - tx1) * 0.45); };
    stroke([[tx1, ty], [tx2, ty]], "rgba(210, 232, 240, 0.28)", 4);

    var targetPos = mapX(lv.lanes[chosen]);
    var sensedPos = mapX(sensedX);
    var err = lv.lanes[chosen] - sensedX;

    // 偏差高亮段
    if (Math.abs(targetPos - sensedPos) > 2) {
      stroke([[sensedPos, ty], [targetPos, ty]], Math.abs(err) > 0.14 ? "#ff8866" : "#70ebc0", 5);
    }
    // 期望目标绿点
    oval(targetPos, ty, 6.5, 6.5, "#67f0be");
    // 实测船位金针
    oval(sensedPos, ty, 5.5, 5.5, "#ffd46b");

    context.font = "700 12px sans-serif";
    context.textBaseline = "middle";
    context.textAlign = "left";
    context.fillStyle = "#b8f3df";
    context.fillText("● 期望目标", bx + 12, by + 15);
    context.fillStyle = "#ffd97d";
    context.fillText("● 检测船位", bx + 12, by + 32);

    context.textAlign = "right";
    var badgeText = boostTimer > 0 ? "⚡ 稳舵闭环 +1" : (inFog(elapsed) ? "迷雾·采样变慢" : (MODES[controllerMode].name + "反馈"));
    context.fillStyle = boostTimer > 0 ? "#ffe07d" : (inFog(elapsed) ? "#a5e4ff" : "#d8ece6");
    context.fillText(badgeText, bx + bw - 12, by + 15);
    var cmdText = Math.abs(err) < 0.03 ? "✓ 已对准航道" : (err > 0 ? "→ 向右纠偏" : "← 向左纠偏");
    context.fillStyle = Math.abs(err) < 0.03 ? "#7af2c4" : "#ffc570";
    context.fillText(cmdText, bx + bw - 12, by + 32);
    context.restore();
  }

  function drawVortexes() {
    if (!curLevel().vortex) return;
    context.save();
    for (var i = 0; i < 2; i += 1) {
      var side = i === 0 ? -0.34 : 0.34;
      var depth = ((elapsed * 0.32 + i * 0.5) % 0.85) + 0.12;
      var p = project(side, depth);
      var r = (24 + i * 6) * p.scale;
      context.strokeStyle = "rgba(118, 224, 255, " + (0.45 * (1 - depth * 0.5)) + ")";
      context.lineWidth = 2.2 * p.scale;
      context.beginPath();
      var ang = elapsed * (i === 0 ? 4.5 : -4.5);
      context.arc(p.x, p.y, r, ang, ang + Math.PI * 1.45);
      context.stroke();
      context.beginPath();
      context.arc(p.x, p.y, r * 0.58, ang + 1.2, ang + 1.2 + Math.PI * 1.3);
      context.stroke();
    }
    context.restore();
  }

  function drawCurrent() {
    var force = waterPush(elapsed);
    if (Math.abs(force) < 0.08) return;
    var sign = force > 0 ? 1 : -1;
    var strong = Math.abs(force) > 1.05;
    var lines = strong ? 11 : 7;
    context.save();
    context.globalAlpha = Math.min(0.95, 0.35 + Math.abs(force) * 0.42);
    for (var i = 0; i < lines; i += 1) {
      var speed = 1.7 + Math.abs(force) * 1.05;
      var stepPos = (elapsed * speed + i * 0.27) % 2.4;
      var x = (0.5 + sign * (stepPos - 1.2) * 0.39) * WIDTH;
      var y = HEIGHT * (0.55 + i * 0.024);
      var width = 42 + i * 3;
      context.beginPath();
      context.moveTo(x - sign * width, y + 3);
      context.quadraticCurveTo(x, y - 9, x + sign * width, y);
      context.lineWidth = strong ? 2.8 : 2.0;
      context.strokeStyle = strong ? "#6ee7ff" : "#a5dffc";
      context.stroke();
      stroke([[x + sign * (width - 10), y - 7], [x + sign * width, y], [x + sign * (width - 10), y + 8]], "#d6f6ff", strong ? 2.4 : 2.0);
    }
    context.restore();
  }

  function drawGuide() {
    var lanes = curLevel().lanes;
    var pulse = 0.16 + Math.sin(elapsed * 5) * 0.05;
    context.save();
    context.globalAlpha = playing ? 1 : 0.65;
    for (var i = 0; i < 8; i += 1) {
      var depth = 0.28 + ((i * 0.085 + elapsed * 0.13) % 0.68);
      var guide = project(lanes[chosen], depth);
      oval(guide.x, guide.y, 5 * guide.scale, 2.1 * guide.scale, boostTimer > 0 ? "rgba(120,255,210,0.42)" : ("rgba(255,228,166," + pulse + ")"));
    }
    context.restore();
  }

  function drawStars() {
    var lv = curLevel();
    if (!lv.stars || !lv.stars.length) return;
    for (var i = 0; i < lv.stars.length; i += 1) {
      if (starCollected[i]) continue;
      var st = lv.stars[i];
      var until = st.at - elapsed;
      if (until > lv.lookAhead || until < -0.5) continue;
      var depth = 1 - until / lv.lookAhead;
      if (depth <= 0) continue;
      var p = project(lv.lanes[st.lane], depth);
      var r = 15 * p.scale;
      var bob = Math.sin(elapsed * 7 + i) * 5 * p.scale;
      context.save();
      oval(p.x, p.y - 16 * p.scale + bob, r * 1.4, r * 1.4, "rgba(255, 232, 117, 0.28)");
      // 五角星
      context.beginPath();
      for (var k = 0; k < 10; k += 1) {
        var rad = k % 2 === 0 ? r : r * 0.45;
        var a = -Math.PI / 2 + k * Math.PI / 5 + elapsed * 2.2;
        var sx = p.x + Math.cos(a) * rad;
        var sy = p.y - 16 * p.scale + bob + Math.sin(a) * rad;
        if (k === 0) context.moveTo(sx, sy);
        else context.lineTo(sx, sy);
      }
      context.closePath();
      context.fillStyle = COLORS.star;
      context.fill();
      context.lineWidth = 2;
      context.strokeStyle = "#b87614";
      context.stroke();
      context.restore();
    }
  }

  function drawGate(gate, lane, depth, next, until) {
    var lanes = curLevel().lanes;
    var blocked = isBlocked(gate, lane);
    var narrow = !blocked && lane === gate.narrow;
    var lateral = lanes[lane];

    // 创新机制：动态移位灯门（在到达前 3.2s → 2.0s 平滑从 shiftFrom 滑入 narrow 航道）
    var shifting = false;
    if (narrow && typeof gate.shiftFrom === "number" && until > 2.0) {
      var frac = clamp((3.2 - until) / 1.2, 0, 1);
      var ease = frac * frac * (3 - 2 * frac);
      lateral = lanes[gate.shiftFrom] + (lanes[gate.narrow] - lanes[gate.shiftFrom]) * ease;
      shifting = true;
    }

    var color = blocked ? COLORS.blocked : (narrow ? COLORS.narrow : COLORS.safe);
    var middle = project(lateral, depth);
    var half = halfOpening(gate, lane) * (100 + Math.pow(depth, 1.75) * 297);
    var x1 = middle.x - half;
    var x2 = middle.x + half;
    var y = middle.y;
    var scale = middle.scale;
    var poleTop = y - 57 * scale;
    var lit = result && result.at === gate.at && result.lane === lane && result.points > 0;

    context.save();
    context.globalAlpha = next || lit ? 1 : 0.64;
    oval(middle.x, y + 4 * scale, half + 14 * scale, 7 * scale, "rgba(6,28,45,0.43)");
    stroke([[x1, y], [x2, y]], color, Math.max(1.2, 2.3 * scale));
    [x1, x2].forEach(function (x) {
      oval(x, y + 2 * scale, 10 * scale, 4 * scale, "rgba(6,28,45,0.68)");
      stroke([[x, y], [x, poleTop]], "#524b53", 7 * scale);
      stroke([[x - 1.6 * scale, y], [x - 1.6 * scale, poleTop]], color, 1.65 * scale);
      oval(x, poleTop, 4.2 * scale, 4.2 * scale, color);
    });

    if (blocked) {
      path([
        [middle.x - half * 0.72, y + 3 * scale],
        [middle.x - half * 0.35, y - 24 * scale],
        [middle.x + half * 0.15, y - 28 * scale],
        [middle.x + half * 0.68, y + 3 * scale]
      ], "#3d3138");
      stroke([[x1 + 4 * scale, poleTop + 8 * scale], [x2 - 4 * scale, y - 6 * scale]], COLORS.blocked, 2.6 * scale);
      stroke([[x2 - 4 * scale, poleTop + 8 * scale], [x1 + 4 * scale, y - 6 * scale]], COLORS.blocked, 2.6 * scale);
    } else {
      context.beginPath();
      context.moveTo(x1, poleTop);
      context.quadraticCurveTo(middle.x, poleTop + 15 * scale, x2, poleTop);
      context.lineWidth = 1.45 * scale;
      context.strokeStyle = color;
      context.stroke();

      var lanterns = narrow ? [-1, 1] : [0];
      lanterns.forEach(function (side) {
        var x = middle.x + side * 13 * scale;
        var top = poleTop + 10 * scale;
        stroke([[x, top - 5 * scale], [x, top + 4 * scale]], color, 1.1 * scale);
        if (lit) oval(x, top + 10 * scale, 16 * scale, 15 * scale, "rgba(255,211,112,0.28)");
        oval(x, top + 9 * scale, 6.8 * scale, 8.1 * scale, lit ? color : (narrow ? "#ad795c" : "#4d9b9a"));
        if (lit) oval(x, top + 7 * scale, 3.4 * scale, 3.2 * scale, "#fff1c6");
      });
    }

    if (next && depth > 0.42) {
      context.font = "700 " + Math.round(12 + 5 * scale) + "px sans-serif";
      context.textAlign = "center";
      context.textBaseline = "middle";
      context.lineWidth = 4;
      context.strokeStyle = "#173549";
      var label = blocked ? "×" : (narrow ? (shifting ? (gate.narrow > gate.shiftFrom ? "移→+2" : "←移+2") : (boostTimer > 0 ? "+3" : "+2")) : "+1");
      context.strokeText(label, middle.x, poleTop - 13 * scale);
      context.fillStyle = shifting ? "#ffe875" : color;
      context.fillText(label, middle.x, poleTop - 13 * scale);
    }
    context.restore();
  }

  function drawGates() {
    var lv = curLevel();
    var next = nextGate();
    for (var index = lv.gates.length - 1; index >= 0; index -= 1) {
      var gate = lv.gates[index];
      var until = gate.at - elapsed;
      if (until > lv.lookAhead + 1.5 || until < -1.4) continue;
      var depth = 1 - until / lv.lookAhead;
      if (depth <= 0) continue;
      for (var lane = 0; lane < lv.lanes.length; lane += 1) {
        drawGate(gate, lane, depth, gate === next, until);
      }
    }
  }

  function drawFogBand() {
    if (!inFog(elapsed)) return;
    context.save();
    var alpha = boostTimer > 0 ? 0.14 : 0.34;
    var grad = context.createLinearGradient(0, HEIGHT * 0.25, 0, HEIGHT * 0.85);
    grad.addColorStop(0, "rgba(210, 236, 245, 0)");
    grad.addColorStop(0.45, "rgba(210, 236, 245, " + alpha + ")");
    grad.addColorStop(1, "rgba(210, 236, 245, 0)");
    context.fillStyle = grad;
    context.fillRect(0, HEIGHT * 0.25, WIDTH, HEIGHT * 0.62);
    context.restore();
  }

  function drawWake() {
    trail.forEach(function (sample) {
      var age = elapsed - sample.time;
      var p = project(sample.x, 1);
      var alpha = Math.max(0, 0.27 * (1 - age / 1.0));
      var y = p.y + 13 + age * 56;
      var x = p.x;
      var spread = age * 16;
      var col = sample.boosted ? ("rgba(255,222,120," + alpha + ")") : ("rgba(143,222,241," + alpha + ")");
      oval(x - spread, y, 15 + age * 8, 1.45, col);
      oval(x + spread, y + 3, 13 + age * 5, 1.25, col);
    });
  }

  function drawBoat() {
    var point = project(boat.x, 1);
    var bob = Math.sin(elapsed * 8) * (playing ? 2.4 : 0);
    var tilt = boat.velocity * 0.22;
    oval(point.x, point.y + 8, 39, 10, "rgba(0,25,42,0.45)");
    context.save();
    context.translate(point.x, point.y + bob);
    if (boostTimer > 0) {
      oval(0, 0, 54 + Math.sin(elapsed * 16) * 4, 24, "rgba(255, 224, 120, 0.24)");
      context.strokeStyle = "rgba(110, 248, 200, 0.8)";
      context.lineWidth = 2.4;
      context.beginPath();
      context.ellipse(0, 2, 46, 20, 0, 0, Math.PI * 2);
      context.stroke();
    }
    context.rotate(tilt);
    path([[-34, 3], [0, -25], [36, 3], [23, 16], [-24, 16]], "#915b44");
    path([[-35, 1], [0, -26], [35, 1], [23, 12], [0, 8], [-23, 12]], boostTimer > 0 ? "#fff0b3" : "#f3dea5");
    path([[-35, 1], [0, -19], [0, 8], [-23, 12]], "#fff3cb");
    path([[35, 1], [0, -19], [0, 8], [23, 12]], "#e2bb77");
    path([[-16, 2], [0, -30], [16, 2], [0, 10]], "#fff8e1");
    stroke([[0, -30], [0, 10]], "#d29c65", 1.4);
    oval(0, -12, 3.3, 3.3, boostTimer > 0 ? "#ffe066" : "#75ead2");
    context.restore();
  }

  function drawResult() {
    if (starPopup && elapsed - starPopup.at <= 1.1) {
      var sa = elapsed - starPopup.at;
      var sp = project(starPopup.x, 1);
      context.save();
      context.globalAlpha = 1 - sa / 1.1;
      context.font = "bold 28px sans-serif";
      context.textAlign = "center";
      context.lineWidth = 5;
      context.strokeStyle = "#2b1d08";
      context.strokeText(starPopup.text, sp.x, sp.y - 88 - sa * 44);
      context.fillStyle = COLORS.star;
      context.fillText(starPopup.text, sp.x, sp.y - 88 - sa * 44);
      context.restore();
    }
    if (!result) return;
    var age = elapsed - result.at;
    if (age > 1.4) return;
    var lanes = curLevel().lanes;
    var laneIdx = clamp(result.lane, 0, lanes.length - 1);
    var centerPt = project(lanes[laneIdx], 1);
    context.save();
    context.globalAlpha = 1 - age / 1.4;
    if (result.points) {
      var count = result.points >= 3 ? 18 : (result.points === 2 ? 13 : 7);
      for (var i = 0; i < count; i += 1) {
        var angle = i * Math.PI * 2 / count + 0.3;
        var radius = (12 + age * 76) * (0.78 + (i % 3) * 0.11);
        var x = centerPt.x + Math.cos(angle) * radius;
        var y = centerPt.y - 43 - age * 42 + Math.sin(angle) * radius * 0.57;
        oval(x, y, 2.6, 2.6, i % 2 ? COLORS.narrow : COLORS.soft);
      }
    }
    context.font = "bold 32px sans-serif";
    context.textAlign = "center";
    context.lineWidth = 5;
    context.strokeStyle = "#24354b";
    var txt = result.points ? ("+" + result.points + (result.boosted ? " ⚡" : "")) : (result.hitRock ? "撞礁!" : "偏了");
    context.strokeText(txt, centerPt.x, centerPt.y - 79 - age * 39);
    context.fillStyle = result.points ? (result.points >= 2 ? COLORS.narrow : COLORS.safe) : COLORS.blocked;
    context.fillText(txt, centerPt.x, centerPt.y - 79 - age * 39);
    context.restore();
  }

  function draw() {
    context.clearRect(0, 0, WIDTH, HEIGHT);
    context.save();
    if (shake > 0) {
      var amp = shake * 22;
      context.translate((Math.random() - 0.5) * amp, (Math.random() - 0.5) * amp);
    }
    context.lineCap = "round";
    context.lineJoin = "round";
    drawGuide();
    drawVortexes();
    drawCurrent();
    drawGates();
    drawStars();
    drawFogBand();
    drawWake();
    drawBoat();
    drawResult();
    context.restore();
    if (playing) drawFeedbackHUD();
  }

  start.addEventListener("click", function () {
    var nextAttr = start.getAttribute("data-next-level");
    var nextIdx = nextAttr != null ? parseInt(nextAttr, 10) : levelIndex;
    if (isNaN(nextIdx)) nextIdx = levelIndex;
    if (nextIdx === 0 && levelIndex === LEVELS.length - 1) totalLights = 0;
    startLevel(nextIdx);
  });
  if (replayBtn) {
    replayBtn.addEventListener("click", function () { startLevel(levelIndex); });
  }
  learningNext.addEventListener("click", nextLearningQuestion);
  learningButtons.forEach(function (button, index) {
    if (!button) return;
    button.addEventListener("click", function () { answerLearningQuestion(index); });
  });
  left.addEventListener("click", function () { choose(0); });
  if (center) center.addEventListener("click", function () { choose(1); });
  right.addEventListener("click", function () { choose(curLevel().lanes.length === 3 ? 2 : 1); });
  if (boostBtn) boostBtn.addEventListener("click", activateBoost);
  modeButtons.forEach(function (btn) {
    if (!btn) return;
    btn.addEventListener("click", function () {
      setMode(btn.getAttribute("data-mode"));
    });
  });

  document.addEventListener("keydown", function (event) {
    var key = event.key.toLowerCase();
    if (key === "1") { setMode("soft"); return; }
    if (key === "2") { setMode("balanced"); return; }
    if (key === "3") { setMode("agile"); return; }
    if (!playing) return;
    var three = curLevel().lanes.length === 3;
    if (key === "arrowleft" || key === "a") {
      event.preventDefault();
      choose(0);
    } else if (three && (key === "arrowup" || key === "w" || key === "arrowdown" || key === "s")) {
      event.preventDefault();
      choose(1);
    } else if (key === "arrowright" || key === "d") {
      event.preventDefault();
      choose(three ? 2 : 1);
    } else if (key === " ") {
      event.preventDefault();
      activateBoost();
    }
  });
  document.addEventListener("visibilitychange", function () { timestamp = null; });
  if (mute) {
    mute.setAttribute("aria-label", "静音");
    mute.addEventListener("click", function () {
      muted = !muted;
      mute.setAttribute("aria-pressed", String(muted));
      setText(mute, muted ? "声音关" : "声音开");
      if (!muted) setupAudio();
    });
  }

  updateLifeUI();
  renderLevelStrip();
  updateControls();
  setText(levelLabel, "1 / " + LEVELS.length);
  setText(scoreLabel, "0 / " + LEVELS[0].target);
  setText(timeLabel, LEVELS[0].duration + " 秒");
  setText(roundLabel, "1 / " + LEVELS[0].gates.length);
  draw();
}());
