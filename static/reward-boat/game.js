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
  var left = document.getElementById("left");
  var right = document.getElementById("right");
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
  var DURATION = 45;
  var LANES = [-0.50, 0.50];
  var WIDE = 0.30;
  var NARROW = 0.19;
  var BOAT_HALF_WIDTH = 0.088;
  var GATES = [
    { at: 5.6, narrow: 1, current: 0 },
    { at: 11.5, narrow: 0, current: 0.48 },
    { at: 17.4, narrow: 1, current: -0.42 },
    { at: 23.3, narrow: 0, current: 0.54 },
    { at: 29.2, narrow: 1, current: 0.36 },
    { at: 35.1, narrow: 0, current: -0.51 },
    { at: 41, narrow: 1, current: -0.51 }
  ];
  var COLORS = { safe: "#82e5c5", narrow: "#ffc56d", soft: "#e9e0be" };

  var playing = false;
  var elapsed = 0;
  var timestamp = null;
  var score = 0;
  var streak = 0;
  var best = 0;
  var crossed = 0;
  var chosen = 0;
  var boat = { x: LANES[0], velocity: 0 };
  var result = null;
  var trail = [];
  var lastWake = 0;
  var audio = null;
  var muted = false;
  var roundsStarted = 0;
  var choiceChangedAt = 0;
  var observedDrift = [];
  var questions = [];
  var questionIndex = 0;
  var learningScore = 0;
  var answered = false;

  canvas.width = WIDTH;
  canvas.height = HEIGHT;

  function clamp(value, low, high) {
    return Math.max(low, Math.min(high, value));
  }

  function setText(node, text) {
    if (node.textContent !== text) node.textContent = text;
  }

  function setOverlay(visible) {
    if (visible) {
      overlay.removeAttribute("hidden");
    } else {
      overlay.setAttribute("hidden", "");
    }
  }

  function choose(lane) {
    if (!playing) return;
    if (chosen !== lane) choiceChangedAt = elapsed;
    chosen = lane;
    updateControls();
  }

  function updateControls() {
    left.disabled = !playing;
    right.disabled = !playing;
    left.setAttribute("aria-pressed", String(playing && chosen === 0));
    right.setAttribute("aria-pressed", String(playing && chosen === 1));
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

  function tone(frequency, offset) {
    if (!audio || muted || audio.state !== "running") return;
    var time = audio.currentTime + offset;
    var note = audio.createOscillator();
    var volume = audio.createGain();
    note.type = "sine";
    note.frequency.value = frequency;
    volume.gain.setValueAtTime(0.001, time);
    volume.gain.exponentialRampToValueAtTime(0.07, time + 0.02);
    volume.gain.exponentialRampToValueAtTime(0.001, time + 0.28);
    note.connect(volume);
    volume.connect(audio.destination);
    note.start(time);
    note.stop(time + 0.3);
  }

  function startGame() {
    if (playing) return;
    setupAudio();
    playing = true;
    elapsed = 0;
    timestamp = null;
    score = 0;
    streak = 0;
    best = 0;
    crossed = 0;
    chosen = 0;
    choiceChangedAt = 0;
    observedDrift = [null, null];
    roundsStarted += 1;
    learningQuiz.hidden = true;
    learningNext.hidden = true;
    overlay.classList.remove("quiz-round");
    stage.classList.remove("has-learning-quiz");
    boat = { x: LANES[0], velocity: 0 };
    result = null;
    trail = [];
    lastWake = 0;
    setOverlay(false);
    updateControls();
    left.focus();
    updateReadout();
    draw();
    window.requestAnimationFrame(frame);
  }

  function finishGame() {
    playing = false;
    updateControls();
    setText(timeLabel, "0 秒");
    setText(kicker, "船已靠岸");
    setText(title, "点亮了 " + score + " 盏灯");
    setText(detail, "通过 " + crossed + " 道灯门" + (best > 1 ? " · 最长连续通过 " + best + " 道" : ""));
    setText(start, "再玩一局");
    setOverlay(true);
    showLearningQuestions();
  }

  function observeDrift(current) {
    var displacement = boat.x - LANES[chosen];
    // A recent target change can move the reference, so use settled choices for the question.
    if (elapsed - choiceChangedAt < 1 || Math.abs(current) < 0.18 || current * displacement <= 0) return;
    var distance = Math.abs(displacement);
    if (distance < 0.035 || distance > 0.2) return;
    var side = displacement < 0 ? 0 : 1;
    if (!observedDrift[side] || distance > observedDrift[side].distance) {
      observedDrift[side] = { side: side, lane: chosen, distance: distance };
    }
  }

  function makeQuestions() {
    var replay = roundsStarted % 2 === 0;
    var drift = observedDrift[replay ? 0 : 1] || observedDrift[replay ? 1 : 0];
    var side = drift ? drift.side : (replay ? 0 : 1);
    var position = side === 0 ? "左侧" : "右侧";
    var correction = side === 0 ? "右" : "左";
    var gate = (drift ? drift.lane : chosen) === 0 ? "左灯门" : "右灯门";
    var situation = (drift ? "这一局" : "假设下一段") + "选了" + gate + "，实测船位偏在目标的" + position + "。";
    return [
      {
        prompt: situation + "哪一项是纸船获得的反馈信息？",
        options: ["检测到的船位偏在目标的" + position, "玩家选中" + gate + "作为目标"],
        answer: 0,
        reason: "玩家选门给纸船设定了目标。系统检测到实际船位，在这一步取得了关于结果的反馈。",
        hint: "回想两条信息从哪里来。哪一条来自对实际船位的检测？"
      },
      {
        prompt: situation + "比较实际船位与目标后，该给船桨哪条指令？",
        options: ["往左划", "往右划"],
        answer: 1 - side,
        reason: "实际船位在目标的" + position + "。控制器比较两个位置，送出往" + correction + "划的指令。",
        hint: "看清纸船现在偏在哪一边，再判断哪边能划回目标。"
      },
      {
        prompt: replay ? "快到窄门时，纸船刚划过一下，水流还在推。怎么确认它现在对准了门？"
          : "纸船朝目标划了一下。水流还在变，下一步怎么知道要不要继续纠偏？",
        options: ["把刚才的划桨指令再发一遍", "再测当前船位，传回控制器比较"],
        answer: 1,
        reason: "划桨和水流都会改变船位。把新的实测位置送回控制器，与目标比较后才能决定下一步。",
        hint: "纸船动过以后，想想还需要把哪条新的信息送回去。"
      }
    ];
  }

  function showLearningQuestions() {
    questions = makeQuestions();
    questionIndex = 0;
    learningScore = 0;
    learningQuiz.hidden = false;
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
    return lane === gate.narrow ? NARROW : WIDE;
  }

  function cross(gate, x) {
    var lane = x < 0 ? 0 : 1;
    var distance = Math.abs(x - LANES[lane]);
    var opening = halfOpening(gate, lane);
    var points = distance + BOAT_HALF_WIDTH <= opening ? (lane === gate.narrow ? 2 : 1) : 0;
    if (points) {
      score += points;
      crossed += 1;
      streak += 1;
      best = Math.max(best, streak);
      tone(points === 2 ? 659.25 : 523.25, 0);
      tone(points === 2 ? 987.77 : 783.99, 0.085);
    } else {
      streak = 0;
    }
    result = { at: gate.at, lane: lane, points: points, streak: streak };
  }

  function nextGate() {
    for (var i = 0; i < GATES.length; i += 1) {
      if (GATES[i].at > elapsed) return GATES[i];
    }
    return null;
  }

  function waterPush(time) {
    var push = 0;
    GATES.forEach(function (gate) {
      var p = (time - gate.at + 2.6) / 3.4;
      if (p > 0 && p < 1) push += gate.current * Math.sin(Math.PI * p);
    });
    return push;
  }

  function step(dt) {
    var priorTime = elapsed;
    var priorX = boat.x;
    elapsed = Math.min(DURATION, elapsed + dt);

    // Aim for the chosen gate by measuring the boat again on every update.
    // The current acts separately, so choosing a gate does not teleport the boat.
    var error = LANES[chosen] - boat.x;
    var steering = clamp(error * 4.85, -1.38, 1.38);
    var current = waterPush(elapsed);
    boat.velocity += (steering + current - boat.velocity) * Math.min(1, 9 * dt);
    boat.x = clamp(boat.x + boat.velocity * dt, -0.94, 0.94);
    observeDrift(current);

    GATES.forEach(function (gate) {
      if (gate.at > priorTime && gate.at <= elapsed) {
        var fraction = (gate.at - priorTime) / (elapsed - priorTime);
        cross(gate, priorX + (boat.x - priorX) * fraction);
      }
    });

    if (elapsed - lastWake >= 0.07) {
      trail.push({ x: boat.x, time: elapsed });
      lastWake = elapsed;
    }
    if (trail.length && elapsed - trail[0].time > 1.1) trail.shift();
  }

  function updateReadout() {
    var next = nextGate();
    setText(scoreLabel, String(score));
    setText(timeLabel, Math.ceil(DURATION - elapsed) + " 秒");
    setText(roundLabel, next ? (GATES.indexOf(next) + 1) + " / " + GATES.length : GATES.length + " / " + GATES.length);

    if (result && elapsed - result.at < 1.7) {
      if (result.points) {
        var message = result.points === 2 ? "窄门穿过，两盏灯亮了！" : "宽门穿过，点亮一盏！";
        if (result.streak > 1) message += " 连续 " + result.streak + " 道";
        setText(status, message);
      } else {
        setText(status, "纸船偏离了门口，继续挑战下一道。");
      }
      return;
    }

    var current = waterPush(elapsed);
    var offset = LANES[chosen] - boat.x;
    if (Math.abs(current) > 0.12) {
      var direction = current > 0 ? "右" : "左";
      var correction = Math.abs(offset) > 0.018 ? "，纸船向" + (offset > 0 ? "右" : "左") + "修正" : "";
      setText(status, "水流向" + direction + correction + "。");
    } else if (next) {
      var narrowSide = next.narrow === 0 ? "左" : "右";
      setText(status, "下一道窄门在" + narrowSide + "，可以点亮两盏。");
    } else {
      setText(status, "最后一道灯门已过，纸船准备靠岸。");
    }
  }

  function frame(now) {
    if (!playing) return;
    if (timestamp === null) timestamp = now;
    var remaining = Math.min(0.25, Math.max(0, (now - timestamp) / 1000));
    timestamp = now;
    // Keep noticeably slower displays on the same clock without a large physics kick.
    if (!document.hidden) {
      while (remaining > 0.00001 && elapsed < DURATION) {
        var slice = Math.min(remaining, 1 / 60);
        step(slice);
        remaining -= slice;
      }
    }
    updateReadout();
    draw();
    if (elapsed >= DURATION) finishGame();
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
    var sign = Math.sign(force);
    context.save();
    context.globalAlpha = 0.32 + Math.abs(force) * 0.62;
    for (var i = 0; i < 6; i += 1) {
      var step = (elapsed * 1.48 + i * 0.38) % 2.4;
      var x = (0.5 + sign * (step - 1.2) * 0.35) * WIDTH;
      var y = HEIGHT * (0.61 + i * 0.034);
      var width = 39 + i * 3;
      context.beginPath();
      context.moveTo(x - sign * width, y + 3);
      context.quadraticCurveTo(x, y - 8, x + sign * width, y);
      context.lineWidth = 1.8;
      context.strokeStyle = "#a5dffc";
      context.stroke();
      stroke([[x + sign * (width - 9), y - 6], [x + sign * width, y], [x + sign * (width - 9), y + 7]], "#beeef4", 1.8);
    }
    context.restore();
  }

  function drawGuide() {
    var pulse = 0.14 + Math.sin(elapsed * 5) * 0.05;
    context.save();
    context.globalAlpha = playing ? 1 : 0.65;
    for (var i = 0; i < 8; i += 1) {
      var depth = 0.28 + ((i * 0.085 + elapsed * 0.11) % 0.68);
      var guide = project(LANES[chosen], depth);
      oval(guide.x, guide.y, 5 * guide.scale, 2.1 * guide.scale, "rgba(255,228,166," + pulse + ")");
    }
    context.restore();
  }

  function drawGate(gate, lane, depth, next) {
    var narrow = lane === gate.narrow;
    var color = narrow ? COLORS.narrow : COLORS.safe;
    var middle = project(LANES[lane], depth);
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

    if (next && depth > 0.55) {
      context.font = "700 " + Math.round(12 + 5 * scale) + "px sans-serif";
      context.textAlign = "center";
      context.textBaseline = "middle";
      context.lineWidth = 4;
      context.strokeStyle = "#173549";
      var label = narrow ? "+2" : "+1";
      context.strokeText(label, middle.x, poleTop - 13 * scale);
      context.fillStyle = color;
      context.fillText(label, middle.x, poleTop - 13 * scale);
    }
    context.restore();
  }

  function drawGates() {
    var next = nextGate();
    for (var index = GATES.length - 1; index >= 0; index -= 1) {
      var gate = GATES[index];
      var until = gate.at - elapsed;
      if (until > 13.0 || until < -1.6) continue;
      var depth = 1 - until / 11;
      if (depth <= 0) continue;
      drawGate(gate, 0, depth, gate === next);
      drawGate(gate, 1, depth, gate === next);
    }
  }

  function drawWake() {
    trail.forEach(function (sample) {
      var age = elapsed - sample.time;
      var p = project(sample.x, 1);
      var alpha = Math.max(0, 0.27 * (1 - age / 1.1));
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
    var tilt = boat.velocity * 0.16;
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
    if (!result || !result.points) return;
    var age = elapsed - result.at;
    if (age > 1.6) return;
    var center = project(LANES[result.lane], 1);
    context.save();
    context.globalAlpha = 1 - age / 1.6;
    var count = result.points === 2 ? 13 : 7;
    for (var i = 0; i < count; i += 1) {
      var angle = i * Math.PI * 2 / count + 0.3;
      var radius = (12 + age * 72) * (0.78 + (i % 3) * 0.11);
      var x = center.x + Math.cos(angle) * radius;
      var y = center.y - 43 - age * 42 + Math.sin(angle) * radius * 0.57;
      oval(x, y, 2.4, 2.4, i % 2 ? COLORS.narrow : COLORS.soft);
    }
    context.font = "bold 32px sans-serif";
    context.textAlign = "center";
    context.lineWidth = 5;
    context.strokeStyle = "#24354b";
    context.strokeText("+" + result.points, center.x, center.y - 79 - age * 39);
    context.fillStyle = result.points === 2 ? COLORS.narrow : COLORS.safe;
    context.fillText("+" + result.points, center.x, center.y - 79 - age * 39);
    context.restore();
  }

  function draw() {
    context.clearRect(0, 0, WIDTH, HEIGHT);
    context.lineCap = "round";
    context.lineJoin = "round";
    drawGuide();
    drawCurrent();
    drawGates();
    drawWake();
    drawBoat();
    drawResult();
  }

  start.addEventListener("click", startGame);
  learningNext.addEventListener("click", nextLearningQuestion);
  learningButtons.forEach(function (button, index) {
    button.addEventListener("click", function () { answerLearningQuestion(index); });
  });
  left.addEventListener("click", function () { choose(0); });
  right.addEventListener("click", function () { choose(1); });
  document.addEventListener("keydown", function (event) {
    if (!playing) return;
    var key = event.key.toLowerCase();
    if (key === "arrowleft" || key === "a") {
      event.preventDefault();
      choose(0);
    } else if (key === "arrowright" || key === "d") {
      event.preventDefault();
      choose(1);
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
  setText(scoreLabel, "0");
  setText(timeLabel, DURATION + " 秒");
  setText(roundLabel, "1 / " + GATES.length);
  draw();
}());
