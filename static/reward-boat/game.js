(function () {
  "use strict";

  var canvas = document.getElementById("game");
  var context = canvas.getContext("2d");
  var overlay = document.getElementById("screen");
  var stage = document.getElementById("stage");
  var kicker = document.getElementById("overlay-kicker");
  var title = document.getElementById("overlay-title");
  var detail = document.getElementById("overlay-copy");
  var start = document.getElementById("start");
  var replayBtn = document.getElementById("replay-level");
  var left = document.getElementById("left");
  var center = document.getElementById("center");
  var right = document.getElementById("right");
  var levelLabel = document.getElementById("level");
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
  var learningButtons = [document.getElementById("learning-answer-a"), document.getElementById("learning-answer-b")];
  var learningAward = document.getElementById("learning-award");
  var learningFeedback = document.getElementById("learning-feedback");
  var learningNext = document.getElementById("learning-next");

  var WIDTH = 1024;
  var HEIGHT = 576;
  var BOAT_HALF_WIDTH = 0.082;
  var COLORS = { safe: "#82e5c5", narrow: "#ffc56d", blocked: "#f06a6a", soft: "#e9e0be" };

  // 5 关递进配置：航道数、强水流动力、门宽、航速、暗红礁石封道逐关提升
  var LEVELS = [
    {
      name: "暮色初航",
      desc: "熟悉选门与自动纠偏：宽门 +1，窄门 +2，点亮至少 7 盏灯即可晋级。",
      lanes: [-0.50, 0.50],
      duration: 34,
      target: 7,
      wide: 0.28,
      narrow: 0.175,
      steerGain: 3.8,
      maxSteer: 1.80,
      response: 7.6,
      lookAhead: 9.8,
      surge: 0.18,
      gates: [
        { at: 4.6, narrow: 1, current: 0.65 },
        { at: 9.2, narrow: 0, current: 0.90 },
        { at: 13.8, narrow: 1, current: -0.95 },
        { at: 18.4, narrow: 0, current: 1.00 },
        { at: 23.0, narrow: 1, current: -0.98 },
        { at: 27.6, narrow: 0, current: 1.05 },
        { at: 32.0, narrow: 1, current: -1.06 }
      ]
    },
    {
      name: "急流回弯",
      desc: "急流冲偏明显、门距更密！船靠反馈纠偏需要时间，提前换道才能稳穿窄门（目标 9 盏）。",
      lanes: [-0.52, 0.52],
      duration: 33,
      target: 9,
      wide: 0.25,
      narrow: 0.168,
      steerGain: 3.8,
      maxSteer: 1.95,
      response: 7.4,
      lookAhead: 8.6,
      surge: 0.20,
      gates: [
        { at: 4.2, narrow: 0, current: 1.15 },
        { at: 8.0, narrow: 1, current: -1.22 },
        { at: 11.8, narrow: 0, current: 1.28 },
        { at: 15.6, narrow: 1, current: -1.32 },
        { at: 19.4, narrow: 1, current: 1.34 },
        { at: 23.2, narrow: 0, current: -1.38 },
        { at: 27.0, narrow: 1, current: 1.40 },
        { at: 30.8, narrow: 0, current: -1.42 }
      ]
    },
    {
      name: "三道灯阵",
      desc: "解锁【中间航道】！激流冲刷下避开暗红礁石封道（×），选准窄门连击得分（目标 11 盏）。",
      lanes: [-0.58, 0.0, 0.58],
      duration: 35,
      target: 11,
      wide: 0.235,
      narrow: 0.165,
      steerGain: 4.0,
      maxSteer: 2.15,
      response: 7.6,
      lookAhead: 8.4,
      surge: 0.21,
      gates: [
        { at: 4.2, narrow: 1, blocked: [0], current: 1.05 },
        { at: 7.8, narrow: 2, blocked: [1], current: -1.18 },
        { at: 11.4, narrow: 0, blocked: [2], current: 1.28 },
        { at: 15.0, narrow: 1, blocked: [2], current: -1.34 },
        { at: 18.6, narrow: 2, blocked: [0], current: 1.38 },
        { at: 22.2, narrow: 0, blocked: [1], current: -1.40 },
        { at: 25.8, narrow: 1, blocked: [0], current: 1.44 },
        { at: 29.4, narrow: 2, blocked: [1], current: -1.46 },
        { at: 33.0, narrow: 0, blocked: [2], current: 1.48 }
      ]
    },
    {
      name: "阵风乱流",
      desc: "狂流来回切换、窄门更窄！反馈滞后感增强，必须看清箭流提前抢位（目标 13 盏）。",
      lanes: [-0.60, 0.0, 0.60],
      duration: 34,
      target: 13,
      wide: 0.22,
      narrow: 0.162,
      steerGain: 4.2,
      maxSteer: 2.35,
      response: 7.8,
      lookAhead: 7.6,
      surge: 0.22,
      gates: [
        { at: 3.8, narrow: 2, blocked: [0], current: -1.25 },
        { at: 7.0, narrow: 0, blocked: [1], current: 1.35 },
        { at: 10.2, narrow: 1, blocked: [2], current: -1.40 },
        { at: 13.4, narrow: 2, blocked: [1], current: 1.44 },
        { at: 16.6, narrow: 0, blocked: [2], current: -1.46 },
        { at: 19.8, narrow: 1, blocked: [0], current: 1.48 },
        { at: 23.0, narrow: 2, blocked: [0], current: -1.50 },
        { at: 26.2, narrow: 0, blocked: [1], current: 1.52 },
        { at: 29.4, narrow: 1, blocked: [2], current: -1.54 },
        { at: 32.5, narrow: 2, blocked: [1], current: 1.56 }
      ]
    },
    {
      name: "反馈大师赛",
      desc: "终极挑战！双礁石封道逼出唯一窄门通道，超快节奏＋狂澜激流（目标 15 盏）。",
      lanes: [-0.60, 0.0, 0.60],
      duration: 35,
      target: 15,
      wide: 0.215,
      narrow: 0.160,
      steerGain: 4.5,
      maxSteer: 2.60,
      response: 8.0,
      lookAhead: 7.1,
      surge: 0.22,
      gates: [
        { at: 3.6, narrow: 1, blocked: [0], current: 1.30 },
        { at: 6.6, narrow: 2, blocked: [0, 1], current: -1.36 },
        { at: 9.6, narrow: 0, blocked: [1], current: 1.42 },
        { at: 12.6, narrow: 1, blocked: [0, 2], current: -1.46 },
        { at: 15.6, narrow: 2, blocked: [1], current: 1.50 },
        { at: 18.6, narrow: 0, blocked: [1, 2], current: -1.52 },
        { at: 21.6, narrow: 1, blocked: [2], current: 1.54 },
        { at: 24.6, narrow: 2, blocked: [0, 1], current: -1.56 },
        { at: 27.6, narrow: 0, blocked: [1], current: 1.58 },
        { at: 30.6, narrow: 1, blocked: [0, 2], current: -1.60 },
        { at: 33.4, narrow: 2, blocked: [0, 1], current: 1.62 }
      ]
    }
  ];

  var levelIndex = 0;
  var maxClearedLevel = 0;
  var playing = false;
  var elapsed = 0;
  var timestamp = null;
  var score = 0;
  var totalLights = 0;
  var streak = 0;
  var best = 0;
  var crossed = 0;
  var chosen = 0;
  var boat = { x: -0.50, velocity: 0 };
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

  function curLevel() {
    return LEVELS[levelIndex];
  }

  function clamp(value, low, high) {
    return Math.max(low, Math.min(high, value));
  }

  function setText(node, text) {
    if (node && node.textContent !== text) node.textContent = text;
  }

  function setOverlay(visible) {
    if (visible) overlay.removeAttribute("hidden");
    else overlay.setAttribute("hidden", "");
  }

  function isBlocked(gate, lane) {
    return !!(gate.blocked && gate.blocked.indexOf(lane) !== -1);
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
    var threeLanes = curLevel().lanes.length === 3;
    left.disabled = !playing;
    right.disabled = !playing;
    if (center) {
      center.hidden = !threeLanes;
      center.disabled = !playing || !threeLanes;
      center.setAttribute("aria-pressed", String(playing && threeLanes && chosen === 1));
    }
    left.setAttribute("aria-pressed", String(playing && chosen === 0));
    right.setAttribute("aria-pressed", String(playing && chosen === (threeLanes ? 2 : 1)));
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

  function startLevel(idx) {
    if (playing) return;
    if (typeof idx === "number") levelIndex = clamp(idx, 0, LEVELS.length - 1);
    var lv = curLevel();
    setupAudio();
    playing = true;
    elapsed = 0;
    timestamp = null;
    score = 0;
    streak = 0;
    best = 0;
    crossed = 0;
    chosen = lv.lanes.length === 3 ? 1 : 0;
    choiceChangedAt = 0;
    observedDrift = [null, null];
    roundsStarted += 1;
    learningQuiz.hidden = true;
    learningNext.hidden = true;
    if (replayBtn) replayBtn.hidden = true;
    overlay.classList.remove("quiz-round");
    stage.classList.remove("has-learning-quiz");
    boat = { x: lv.lanes[chosen], velocity: 0 };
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
          maxClearedLevel: maxClearedLevel,
          gate: crossed,
          score: score,
          totalLights: totalLights,
          quizScore: learningScore,
          quizCompleted: quizCompleted,
          completed: maxClearedLevel >= LEVELS.length
        }
      }, window.location.origin);
    } catch (_e) {}
  }

  function finishGame() {
    var lv = curLevel();
    var cleared = score >= lv.target;
    var isFinal = levelIndex >= LEVELS.length - 1;
    playing = false;
    updateControls();
    setText(timeLabel, "0 秒");

    if (cleared) {
      if (levelIndex + 1 > maxClearedLevel) maxClearedLevel = levelIndex + 1;
      totalLights += score;
      tone(523.25, 0);
      tone(659.25, 0.09);
      tone(783.99, 0.18);
      if (isFinal) {
        setText(kicker, "全部 5 关通关！");
        setText(title, "恭喜成为反馈大师 · 本关 " + score + " 盏灯");
        setText(detail, "通过 " + crossed + " / " + lv.gates.length + " 道灯门" + (best > 1 ? " · 最长连击 " + best : "") + " · 累计点亮 " + totalLights + " 盏灯！");
        setText(start, "从第 1 关再挑战");
        start.setAttribute("data-next-level", "0");
      } else {
        setText(kicker, "第 " + (levelIndex + 1) + " 关通关！");
        setText(title, "点亮 " + score + " 盏灯（目标 " + lv.target + "）");
        var nextLv = LEVELS[levelIndex + 1];
        setText(detail, "下一关「" + nextLv.name + "」：" + nextLv.desc);
        setText(start, "进入第 " + (levelIndex + 2) + " 关");
        start.setAttribute("data-next-level", String(levelIndex + 1));
      }
      if (replayBtn) replayBtn.hidden = false;
    } else {
      setText(kicker, "第 " + (levelIndex + 1) + " 关未达目标");
      setText(title, "点亮了 " + score + " / " + lv.target + " 盏灯");
      setText(detail, "通过 " + crossed + " 道灯门。水流推偏时船需要时间纠偏，提前一步换道更容易穿窄门！");
      setText(start, "重玩第 " + (levelIndex + 1) + " 关");
      start.setAttribute("data-next-level", String(levelIndex));
      if (replayBtn) replayBtn.hidden = true;
    }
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
    setText(learningNumber, "抢灯小问答 " + (questionIndex + 1) + " / " + questions.length);
    setText(learningTotal, "本局学习积分 " + learningScore + " / " + questions.length);
    setText(learningPrompt, question.prompt);
    setText(learningFeedback, "");
    learningButtons.forEach(function (button, index) {
      button.disabled = false;
      setText(button, question.options[index]);
    });
    learningPrompt.focus();
  }

  function answerLearningQuestion(index) {
    var question = questions[questionIndex];
    if (playing || learningQuiz.hidden || answered || !question) return;
    if (question.answer !== index) {
      setText(learningFeedback, question.hint);
      return;
    }
    answered = true;
    learningScore += 1;
    learningChoices.hidden = true;
    learningButtons.forEach(function (button) { button.disabled = true; });
    learningAward.hidden = false;
    setText(learningTotal, "本局学习积分 " + learningScore + " / " + questions.length);
    setText(learningFeedback, question.reason);
    learningNext.hidden = questionIndex + 1 >= questions.length;
    if (learningNext.hidden) {
      quizCompleted = true;
      start.disabled = false;
      if (replayBtn) replayBtn.disabled = false;
      reportProgress();
    }
    (learningNext.hidden ? start : learningNext).focus();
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
    var lanes = curLevel().lanes;
    var lane = nearestLaneIndex(x);
    var blocked = isBlocked(gate, lane);
    var distance = Math.abs(x - lanes[lane]);
    var opening = halfOpening(gate, lane);
    var points = 0;
    if (!blocked && distance + BOAT_HALF_WIDTH <= opening) {
      points = lane === gate.narrow ? 2 : 1;
    }
    if (points) {
      score += points;
      crossed += 1;
      streak += 1;
      best = Math.max(best, streak);
      tone(points === 2 ? 659.25 : 523.25, 0);
      tone(points === 2 ? 987.77 : 783.99, 0.085);
    } else {
      streak = 0;
      shake = blocked ? 0.35 : 0.2;
      tone(196, 0, "sawtooth");
    }
    result = { at: gate.at, lane: lane, points: points, streak: streak, hitRock: blocked };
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
    var push = Math.sin(time * (1.25 + levelIndex * 0.25)) * (lv.surge || 0.20);
    lv.gates.forEach(function (gate) {
      var p = (time - gate.at + 2.40) / 1.95;
      if (p > 0 && p < 1) push += gate.current * Math.sin(Math.PI * p);
    });
    return push;
  }

  function step(dt) {
    var lv = curLevel();
    var priorTime = elapsed;
    var priorX = boat.x;
    elapsed = Math.min(lv.duration, elapsed + dt);
    if (shake > 0) shake = Math.max(0, shake - dt);

    var targetX = lv.lanes[chosen];
    var error = targetX - boat.x;
    var steering = clamp(error * lv.steerGain, -lv.maxSteer, lv.maxSteer);
    var current = waterPush(elapsed);
    boat.velocity += (steering + current - boat.velocity) * Math.min(1, lv.response * dt);
    boat.x = clamp(boat.x + boat.velocity * dt, -0.94, 0.94);
    observeDrift(current);

    lv.gates.forEach(function (gate) {
      if (gate.at > priorTime && gate.at <= elapsed) {
        var fraction = (gate.at - priorTime) / (elapsed - priorTime);
        cross(gate, priorX + (boat.x - priorX) * fraction);
      }
    });

    if (elapsed - lastWake >= 0.06) {
      trail.push({ x: boat.x, time: elapsed });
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

    if (result && elapsed - result.at < 1.35) {
      if (result.points) {
        var message = result.points === 2 ? "窄门穿过，两盏灯亮了！" : "宽门穿过，点亮一盏！";
        if (result.streak > 1) message += " 连续 " + result.streak + " 道";
        setText(status, message);
      } else if (result.hitRock) {
        setText(status, "撞到礁石封道了！提前换到亮灯航道。");
      } else {
        setText(status, "水流推偏擦边了，提前切换留出纠偏时间！");
      }
      return;
    }

    var current = waterPush(elapsed);
    var offset = lv.lanes[chosen] - boat.x;
    if (Math.abs(current) > 0.2) {
      var direction = current > 0 ? "右" : "左";
      var strength = Math.abs(current) > 0.95 ? "强流" : "侧流";
      var correction = Math.abs(offset) > 0.018 ? "，船向" + (offset > 0 ? "右" : "左") + "纠偏" : "";
      setText(status, strength + "向" + direction + correction + "。");
    } else if (next) {
      setText(status, "第 " + (levelIndex + 1) + " 关「" + lv.name + "」：窄门在" + laneName(next.narrow) + "（+2）。");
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
      while (remaining > 0.00001 && elapsed < curLevel().duration) {
        var slice = Math.min(remaining, 1 / 60);
        step(slice);
        remaining -= slice;
      }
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

  function drawCurrent() {
    var force = waterPush(elapsed);
    if (Math.abs(force) < 0.08) return;
    var sign = force > 0 ? 1 : -1;
    var strong = Math.abs(force) > 1.15;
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
      oval(guide.x, guide.y, 5 * guide.scale, 2.1 * guide.scale, "rgba(255,228,166," + pulse + ")");
    }
    context.restore();
  }

  function drawGate(gate, lane, depth, next) {
    var lanes = curLevel().lanes;
    var blocked = isBlocked(gate, lane);
    var narrow = !blocked && lane === gate.narrow;
    var color = blocked ? COLORS.blocked : (narrow ? COLORS.narrow : COLORS.safe);
    var middle = project(lanes[lane], depth);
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
      // 礁石与禁止通行交叉杆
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

    if (next && depth > 0.48) {
      context.font = "700 " + Math.round(12 + 5 * scale) + "px sans-serif";
      context.textAlign = "center";
      context.textBaseline = "middle";
      context.lineWidth = 4;
      context.strokeStyle = "#173549";
      var label = blocked ? "×" : (narrow ? "+2" : "+1");
      context.strokeText(label, middle.x, poleTop - 13 * scale);
      context.fillStyle = color;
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
        drawGate(gate, lane, depth, gate === next);
      }
    }
  }

  function drawWake() {
    trail.forEach(function (sample) {
      var age = elapsed - sample.time;
      var p = project(sample.x, 1);
      var alpha = Math.max(0, 0.27 * (1 - age / 1.0));
      var y = p.y + 13 + age * 56;
      var x = p.x;
      var spread = age * 16;
      oval(x - spread, y, 15 + age * 8, 1.45, "rgba(143,222,241," + alpha + ")");
      oval(x + spread, y + 3, 13 + age * 5, 1.25, "rgba(143,222,241," + alpha + ")");
    });
  }

  function drawBoat() {
    var point = project(boat.x, 1);
    var bob = Math.sin(elapsed * 8) * (playing ? 2.4 : 0);
    var tilt = boat.velocity * 0.22;
    oval(point.x, point.y + 8, 39, 10, "rgba(0,25,42,0.45)");
    context.save();
    context.translate(point.x, point.y + bob);
    context.rotate(tilt);
    path([[-34, 3], [0, -25], [36, 3], [23, 16], [-24, 16]], "#915b44");
    path([[-35, 1], [0, -26], [35, 1], [23, 12], [0, 8], [-23, 12]], "#f3dea5");
    path([[-35, 1], [0, -19], [0, 8], [-23, 12]], "#fff3cb");
    path([[35, 1], [0, -19], [0, 8], [23, 12]], "#e2bb77");
    path([[-16, 2], [0, -30], [16, 2], [0, 10]], "#fff8e1");
    stroke([[0, -30], [0, 10]], "#d29c65", 1.4);
    oval(0, -12, 3.1, 3.1, "#75ead2");
    context.restore();
  }

  function drawResult() {
    if (!result) return;
    var age = elapsed - result.at;
    if (age > 1.4) return;
    var lanes = curLevel().lanes;
    var laneIdx = clamp(result.lane, 0, lanes.length - 1);
    var centerPt = project(lanes[laneIdx], 1);
    context.save();
    context.globalAlpha = 1 - age / 1.4;
    if (result.points) {
      var count = result.points === 2 ? 13 : 7;
      for (var i = 0; i < count; i += 1) {
        var angle = i * Math.PI * 2 / count + 0.3;
        var radius = (12 + age * 72) * (0.78 + (i % 3) * 0.11);
        var x = centerPt.x + Math.cos(angle) * radius;
        var y = centerPt.y - 43 - age * 42 + Math.sin(angle) * radius * 0.57;
        oval(x, y, 2.4, 2.4, i % 2 ? COLORS.narrow : COLORS.soft);
      }
    }
    context.font = "bold 32px sans-serif";
    context.textAlign = "center";
    context.lineWidth = 5;
    context.strokeStyle = "#24354b";
    var txt = result.points ? ("+" + result.points) : (result.hitRock ? "撞礁!" : "偏了");
    context.strokeText(txt, centerPt.x, centerPt.y - 79 - age * 39);
    context.fillStyle = result.points ? (result.points === 2 ? COLORS.narrow : COLORS.safe) : COLORS.blocked;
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
    drawCurrent();
    drawGates();
    drawWake();
    drawBoat();
    drawResult();
    context.restore();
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
    button.addEventListener("click", function () { answerLearningQuestion(index); });
  });
  left.addEventListener("click", function () { choose(0); });
  if (center) center.addEventListener("click", function () { choose(1); });
  right.addEventListener("click", function () { choose(curLevel().lanes.length === 3 ? 2 : 1); });
  document.addEventListener("keydown", function (event) {
    if (!playing) return;
    var key = event.key.toLowerCase();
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

  updateControls();
  setText(levelLabel, "1 / " + LEVELS.length);
  setText(scoreLabel, "0 / " + LEVELS[0].target);
  setText(timeLabel, LEVELS[0].duration + " 秒");
  setText(roundLabel, "1 / " + LEVELS[0].gates.length);
  draw();
}());
