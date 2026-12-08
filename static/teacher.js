"use strict";

var $ = function (id) { return document.getElementById(id); };
var $$ = function (sel) { return Array.prototype.slice.call(document.querySelectorAll(sel)); };

var HINT_QUOTA = 5;
var STATION_META = {
  s1: { label: "S1 直饮台", summary: "事件/过程/反馈补表＋校园迁移" },
  s2: { label: "S2 值日室", summary: "分清人获取反馈 vs 机器自己知道" },
  s3: { label: "S3 热餐台", summary: "微波炉图补检测、比较与回边" }
};
var SORT_LABELS = {
  student_id: "学号",
  name: "姓名",
  entered: "登录",
  s1: "S1",
  s2: "S2",
  s3: "S3",
  station_count: "三站",
  relics: "法宝",
  first_score: "首答",
  recent_score: "最近",
  challenge_score: "挑战",
  passed: "达标／态",
  last_active: "最近活跃"
};
var GOAL_LABELS = {
  G1: "G1 日常事件中的反馈（过半 ≥3/5）",
  G2: "G2 人获取反馈与作用（过半 ≥3/5）",
  G3: "G3 补画含反馈控制图（过半 ≥3/6）"
};

var state = {
  overview: null,
  students: [],
  denom: 0,
  filterCount: 0,
  sort: [],
  scoreKind: "first",
  openDetails: {},
  selectedIds: {},
  pendingResetList: [],
  page: 0,
  pageSize: 40,
  request: 0,
  examClosed: {},
  syncingFilters: false
};

function esc(v) {
  return String(v == null ? "" : v).replace(/[&<>"']/g, function (c) {
    return { "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c];
  });
}

function notice(msg, isError) {
  var box = $("notice");
  if (!msg) {
    box.className = "";
    box.textContent = "";
    return;
  }
  box.className = "notice" + (isError ? " error" : "");
  box.textContent = msg;
}

function xhrGet(url, cb) {
  var x = new XMLHttpRequest();
  x.open("GET", url, true);
  x.onreadystatechange = function () {
    if (x.readyState !== 4) return;
    if (x.status === 200) {
      try { cb(null, JSON.parse(x.responseText)); }
      catch (e) { cb(e); }
    } else {
      cb(new Error("HTTP " + x.status));
    }
  };
  x.send(null);
}

function postJSON(url, body, cb) {
  var x = new XMLHttpRequest();
  x.open("POST", url, true);
  x.setRequestHeader("Content-Type", "application/json");
  x.onreadystatechange = function () {
    if (x.readyState !== 4) return;
    var data = null;
    try { data = JSON.parse(x.responseText || "{}"); } catch (e) {}
    if (x.status >= 200 && x.status < 300 && data && data.ok) cb(null, data);
    else cb(new Error((data && (data.error || data.message)) || ("HTTP " + x.status)));
  };
  x.send(JSON.stringify(body));
}

function stamp(iso) {
  if (!iso) return "暂无";
  return String(iso).replace("T", " ").slice(0, 19);
}

function shortTime(iso) {
  if (!iso) return "—";
  var s = String(iso).replace("T", " ");
  return s.slice(5, 16);
}

function pct(n, d) {
  return d ? Math.round(n * 1000 / d) / 10 : 0;
}

function stationsOf(row) {
  return (row.evidence && row.evidence.stations) || {};
}

function stationCount(row) {
  var st = stationsOf(row);
  return (st.s1 ? 1 : 0) + (st.s2 ? 1 : 0) + (st.s3 ? 1 : 0);
}

function allStations(row) {
  var st = stationsOf(row);
  return !!(st.s1 && st.s2 && st.s3);
}

function scoreOf(row, kind) {
  var block = kind === "latest" ? row.recent_base : row.first_base;
  if (!block) return null;
  return { score: block.score, total: block.total || 16, passed: !!block.base_passed, goals: block.goal_scores || {} };
}

function classLabel(cid) {
  return cid ? (cid + " 班") : "全年级";
}

function fillClassOptions(classes) {
  var opts = '<option value="">全年级</option>';
  (classes || []).forEach(function (c) {
    opts += '<option value="' + esc(c) + '">' + esc(c) + " 班</option>";
  });
  $("classSelect").innerHTML = opts;
  $("filterClass").innerHTML = opts;
}

function syncClassSelects(fromId, value) {
  state.syncingFilters = true;
  if (fromId !== "classSelect") $("classSelect").value = value;
  if (fromId !== "filterClass") $("filterClass").value = value;
  state.syncingFilters = false;
  updateExportHref();
}

function updateExportHref() {
  var cid = $("filterClass").value;
  var el = $("exportCsvBtn");
  if (el) el.href = "/api/teacher/export.csv" + (cid ? ("?class_id=" + encodeURIComponent(cid)) : "");
}

function updateAssessmentUI(serverClosedList) {
  var cid = $("classSelect").value;
  var el = $("assessmentState");
  $("closeExam").disabled = !cid;
  $("openExam").disabled = !cid;
  if (Array.isArray(serverClosedList)) {
    state.examClosed = {};
    serverClosedList.forEach(function (c) { state.examClosed[c] = true; });
  }
  if (!cid) {
    el.className = "assessment-unknown";
    el.textContent = "考核：按班开关";
    return;
  }
  if (state.examClosed[cid]) {
    el.className = "assessment-closed";
    el.textContent = cid + " 班考核：已关闭";
  } else {
    el.className = "assessment-open";
    el.textContent = cid + " 班考核：已开放";
  }
}

function bars(node, items) {
  node.innerHTML = items.map(function (item) {
    var width = item.denominator ? Math.max(0, Math.min(100, item.count * 100 / item.denominator)) : 0;
    var p = item.denominator ? pct(item.count, item.denominator) : 0;
    return '<div class="bar-row">' +
      '<span class="bar-label">' + esc(item.label) + "</span>" +
      '<div class="bar-track"><div class="bar-fill ' + (item.tone || "") + '" style="width:' + width + '%"></div></div>' +
      '<span class="bar-value">' + item.count + " <small>/ " + (item.denominator || 0) + " (" + p + "%)</small></span>" +
      "</div>";
  }).join("");
}

function renderDonut(entered, total) {
  var radius = 56;
  var circ = 2 * Math.PI * radius;
  var ratio = total ? Math.max(0, Math.min(1, entered / total)) : 0;
  var dash = (circ * ratio).toFixed(1);
  var rateText = total ? (pct(entered, total) + "%") : "0%";
  $("donut").innerHTML =
    '<circle cx="90" cy="90" r="' + radius + '" fill="none" stroke="#dbe8df" stroke-width="18"></circle>' +
    '<circle cx="90" cy="90" r="' + radius + '" fill="none" stroke="#175c65" stroke-width="18" stroke-linecap="round" ' +
    'stroke-dasharray="' + dash + " " + circ.toFixed(1) + '" transform="rotate(-90 90 90)"></circle>' +
    '<text x="90" y="84" text-anchor="middle" class="donut-num">' + esc(rateText) + "</text>" +
    '<text x="90" y="106" text-anchor="middle" class="donut-sub">' + entered + " / " + total + " 人</text>" +
    '<text x="90" y="122" text-anchor="middle" class="donut-cap">已进入课堂</text>';
  $("donutLegend").innerHTML =
    '<li><span class="dot entered"></span>已进入课堂 <strong>' + entered + " 人</strong></li>" +
    '<li><span class="dot total"></span>班级固定名单 <strong>' + total + " 人</strong></li>";
}

function renderGoals(o) {
  var goals = (o && o.goals) || {};
  var kd = (o && o.kd_coverage) || {};
  var html = ["G1", "G2", "G3"].map(function (g) {
    var d = goals[g] || { half_passed: 0, tested: 0, half_pass_rate: 0 };
    var rate = d.half_pass_rate || 0;
    var tone = rate >= 75 ? "high" : rate >= 50 ? "mid" : "low";
    return '<div class="goal-item">' +
      '<div class="goal-head"><b>' + esc(GOAL_LABELS[g] || g) + "</b><span>过半 " + d.half_passed + "/" + d.tested + " (" + rate + "%)</span></div>" +
      '<div class="bar-track"><div class="bar-fill ' + tone + '" style="width:' + rate + '%"></div></div>' +
      "</div>";
  }).join("");
  var k1 = kd.K1 || { correct: 0, total: 0 };
  var d1 = kd.D1 || { correct: 0, total: 0 };
  html += '<div class="kd-pills">' +
    '<div class="kd-pill"><span>K1 反馈概念与作用</span><strong>' + k1.correct + "/" + k1.total + "</strong></div>" +
    '<div class="kd-pill"><span>D1 检测-比较-回边</span><strong>' + d1.correct + "/" + d1.total + "</strong></div>" +
    "</div>";
  $("goalsChart").innerHTML = html;
}

function renderMisc(o) {
  var list = (o && o.high_freq_wrong) || [];
  var miscs = (o && o.top_misconceptions) || [];
  var tagsBox = $("miscTags");
  if (!list.length) {
    $("miscChart").innerHTML = '<p class="hint">尚无正式名单学生交卷记录（访客测试号已隔离）。</p>';
    if (tagsBox) tagsBox.innerHTML = "";
    $("miscHint").textContent = "开考交卷后，此处将自动高亮最需讲评的错题与误解点。";
    return;
  }
  var tested = o.tested || 1;
  var items = list.map(function (q) {
    return { label: q.id + " · " + String(q.prompt || "").slice(0, 14) + "…", count: q.count, denominator: tested, tone: "low" };
  });
  bars($("miscChart"), items);
  if (tagsBox) {
    tagsBox.innerHTML = miscs.map(function (m) {
      var exp = String(m.sample_explain || "");
      var shortExp = exp.length > 36 ? (exp.slice(0, 36) + "…") : exp;
      return '<span class="misc-chip" title="' + esc(exp) + '"><b>' +
        esc(m.misconception_id) + "</b> (" + m.count + "人次)" +
        (shortExp ? ("：" + esc(shortExp)) : "") + "</span>";
    }).join("");
  }
  if (miscs.length) {
    $("miscHint").textContent = "课堂讲评建议：重点剖析以上高发误解标签对应题型。";
  }
}

function renderScoreDist(students, denom) {
  var kind = state.scoreKind;
  var scored = [];
  students.forEach(function (r) {
    if (r.guest) return;
    var s = scoreOf(r, kind);
    if (s) scored.push(s);
  });
  var buckets = [
    { label: "13–16 达标", lo: 13, hi: 16, tone: "high" },
    { label: "10–12 待加强", lo: 10, hi: 12, tone: "mid" },
    { label: "0–9 重点关注", lo: 0, hi: 9, tone: "low" }
  ];
  var items = buckets.map(function (b) {
    var n = scored.filter(function (s) { return s.score >= b.lo && s.score <= b.hi; }).length;
    return { label: b.label, count: n, denominator: scored.length || 0, tone: b.tone };
  });
  items.push({ label: "已交 / 固定分母", count: scored.length, denominator: denom, tone: "none" });
  $("scoreHint").textContent = (kind === "first" ? "首次作答" : "最近作答") +
    "口径；各分段基于已提交人数（" + scored.length + " 人），暂未提交不计 0 分。";
  bars($("scoresChart"), items);
}

function renderBoatBoard(data) {
  var rows = (data && data.rows) || [];
  var hint = $("boatHint");
  if (hint) {
    hint.textContent = rows.length
      ? "上船 " + (data.participants || rows.length) + " 人 · 通关 " + (data.completed || 0) +
        " 人 · 最高 " + (data.best_lights || 0) + " 盏；兑换仍关闭。"
      : "学生提交考核后即可试玩《纸船抢灯》，玩过即上榜；兑换仍关闭。";
  }
  if (!rows.length) {
    $("boatRanking").innerHTML = '<li class="empty">尚无学生提交考核并试玩《纸船抢灯》</li>';
    return;
  }
  $("boatRanking").innerHTML = rows.map(function (row, i) {
    var medal = ["gold", "silver", "bronze"][i] || "";
    var total = row.total_levels || 10;
    var lv = Math.min(row.max_cleared_level || 0, total);
    var status = lv + "/" + total + " 关" + (row.completed ? " · 已通关" : "");
    return '<li class="rank-row ' + medal + '">' +
      '<span class="rank-no">' + (row.rank || i + 1) + "</span>" +
      '<span class="rank-name">' + esc(row.display_name) + ' <small class="cls-tag">(' +
        esc(row.class_id) + ")</small></span>" +
      '<span class="rank-score">' + esc(row.total_lights || 0) + " 盏</span>" +
      '<span class="rank-score">' + esc(status) + "</span>" +
      "</li>";
  }).join("");
}

function loadBoatBoard() {
  var cls = $("classSelect") ? $("classSelect").value : "";
  var q = cls && cls !== "all" ? "&class_id=" + encodeURIComponent(cls) : "";
  xhrGet("/api/reward/leaderboard?limit=8" + q, function (err, data) {
    if (err) {
      $("boatRanking").innerHTML = '<li class="empty">榜单读取失败</li>';
      return;
    }
    renderBoatBoard(data);
  });
}

function renderRanking(students) {
  var ranked = students.slice().filter(function (r) { return !r.guest && (r.logged_in || r.first_base); }).map(function (r) {
    var first = scoreOf(r, "first");
    return {
      row: r,
      passed: first && first.passed ? 1 : 0,
      score: first ? first.score : -1,
      stations: stationCount(r)
    };
  }).sort(function (a, b) {
    return b.passed - a.passed || b.score - a.score || b.stations - a.stations ||
      String(a.row.student_id).localeCompare(String(b.row.student_id));
  }).slice(0, 8);

  if (!ranked.length) {
    $("ranking").innerHTML = '<li class="empty">尚无学生进入课堂</li>';
    return;
  }
  $("ranking").innerHTML = ranked.map(function (item, i) {
    var medal = ["gold", "silver", "bronze"][i] || "";
    var first = scoreOf(item.row, "first");
    var stN = stationCount(item.row);
    var status = first ? (first.passed ? "达标" : "待加强") : (stN + "/3 站");
    var scoreText = first ? (first.score + "/" + first.total) : "探索中";
    return '<li class="rank-row ' + medal + '">' +
      '<span class="rank-no">' + (i + 1) + "</span>" +
      '<span class="rank-name">' + esc(item.row.display_name) + ' <small class="cls-tag">(' + esc(item.row.class_id) + ")</small></span>" +
      '<span class="rank-score">' + esc(scoreText) + "</span>" +
      '<span class="rank-score">' + esc(status) + "</span>" +
      "</li>";
  }).join("");
}

function renderOverview(o, allForClass) {
  var denom = o.denominator || 0;
  state.denom = denom;
  $("overviewHeading").textContent = classLabel(o.class_id === "all" ? "" : o.class_id);
  $("overviewDenom").textContent = String(denom);
  $("modeLabel").textContent = classLabel(o.class_id === "all" ? "" : o.class_id);
  $("updated").textContent = "最近同步 " + stamp(o.updated_at);

  var enteredRate = denom ? pct(o.logged_in || 0, denom) : 0;
  $("kpiEntered").textContent = o.logged_in || 0;
  $("kpiEnteredPct").textContent = enteredRate + "%";
  $("kpiEnteredBar").style.width = enteredRate + "%";
  $("kpiEnteredSub").textContent = "固定名单 " + denom + " 人";

  var officialRows = allForClass.filter(function (r) { return !r.guest; });
  var stationFull = officialRows.filter(allStations).length;
  var stationRate = denom ? pct(stationFull, denom) : 0;
  var stMap = o.stations || {};
  $("kpiStations").textContent = stationFull;
  $("kpiStationsPct").textContent = stationRate + "%";
  $("kpiStationsBar").style.width = stationRate + "%";
  $("kpiStationsSub").textContent = "S1 " + (stMap.s1 || 0) + " · S2 " + (stMap.s2 || 0) + " · S3 " + (stMap.s3 || 0);

  var passRate = denom ? pct(o.first_passed || 0, denom) : 0;
  $("kpiPass").textContent = o.first_passed || 0;
  $("kpiPassPct").textContent = passRate + "%";
  $("kpiPassBar").style.width = passRate + "%";
  $("kpiPassSub").textContent = "≥13/16 且 G1–G3 过半 · 含纸船试玩";

  var kind = state.scoreKind;
  var avgVal = kind === "first" ? o.average_first_score : o.average_recent_score;
  $("kpiAvgLabel").textContent = kind === "first" ? "首答平均分" : "最近平均分";
  $("kpiAvg").textContent = avgVal == null ? "—" : avgVal;
  $("kpiAvgBar").style.width = (avgVal != null ? Math.min(100, avgVal * 100 / 16) : 0) + "%";
  $("kpiAvgSub").textContent = "满分 16 · 已提交 " + (o.tested || 0) + " 人";

  var assistedN = o.assisted_count || 0;
  var assistedPct = o.logged_in ? pct(assistedN, o.logged_in) : 0;
  $("kpiRelics").textContent = o.relic_uses || 0;
  $("kpiAssistedPct").textContent = "支架 " + assistedPct + "%";
  $("kpiRelicsBar").style.width = Math.min(100, assistedPct) + "%";
  $("kpiRelicsSub").textContent = "人均 " + (o.relic_avg != null ? o.relic_avg : 0) + " 次 · 含支持 " + assistedN + " 人";

  renderDonut(o.logged_in || 0, denom);
  $("absentNote").textContent = "固定分母 " + denom + " 人";

  bars($("stationsChart"), [
    { label: "S1 直饮台", count: stMap.s1 || 0, denominator: denom, tone: "high" },
    { label: "S2 值日室", count: stMap.s2 || 0, denominator: denom, tone: "mid" },
    { label: "S3 热餐台", count: stMap.s3 || 0, denominator: denom, tone: "mid" }
  ]);
  var rbs = o.relic_by_station || {};
  $("relicDistNote").textContent = "法宝分布：S1 " + (rbs.s1 || 0) + "｜S2 " + (rbs.s2 || 0) + "｜S3 " + (rbs.s3 || 0) + "｜考核 " + (rbs.exam || 0);

  renderScoreDist(allForClass, denom);
  renderRanking(allForClass);
  loadBoatBoard();
  renderGoals(o);
  renderMisc(o);
  updateAssessmentUI(o.exam_closed);
}

function rowValue(row, key) {
  if (key === "student_id") return row.student_id || "";
  if (key === "name") return row.display_name || "";
  if (key === "entered") return row.logged_in ? 1 : null;
  if (key === "s1" || key === "s2" || key === "s3") {
    if (!row.logged_in && !stationsOf(row)[key]) return null;
    return stationsOf(row)[key] ? 1 : 0;
  }
  if (key === "station_count") {
    var cnt = stationCount(row);
    if (!row.logged_in && cnt === 0) return null;
    return cnt;
  }
  if (key === "relics") {
    if (!row.logged_in && !(row.evidence && row.evidence.relics_used)) return null;
    return (row.evidence && row.evidence.relics_used) || 0;
  }
  if (key === "first_score") return row.first_base ? row.first_base.score : null;
  if (key === "recent_score") return row.recent_base ? row.recent_base.score : null;
  if (key === "challenge_score") return row.first_challenge ? row.first_challenge.score : null;
  if (key === "passed") {
    if (!row.first_base) return null;
    return row.first_base.base_passed ? 1 : 0;
  }
  if (key === "last_active") return row.last_active_at || null;
  return null;
}

function sortedStudents(list) {
  var rows = list.slice();
  if (!state.sort.length) {
    rows.sort(function (a, b) {
      var c = String(a.class_id).localeCompare(String(b.class_id));
      if (c) return c;
      return String(a.student_id).localeCompare(String(b.student_id));
    });
    return rows;
  }
  rows.sort(function (a, b) {
    for (var i = 0; i < state.sort.length; i++) {
      var spec = state.sort[i];
      var av = rowValue(a, spec.key);
      var bv = rowValue(b, spec.key);
      if (av == null && bv == null) continue;
      if (av == null) return 1;
      if (bv == null) return -1;
      var cmp = typeof av === "string" ? av.localeCompare(String(bv), "zh-CN") : Number(av) - Number(bv);
      if (cmp) return cmp * spec.direction;
    }
    return String(a.student_id).localeCompare(String(b.student_id));
  });
  return rows;
}

function statusTag(ok, yes, no) {
  return ok
    ? '<span class="status-tag passed">' + yes + "</span>"
    : '<span class="status-tag retest">' + no + "</span>";
}

function evidenceHTML(row) {
  var st = stationsOf(row);
  var sd = row.station_details || {};
  var cards = ["s1", "s2", "s3"].map(function (key) {
    var meta = STATION_META[key];
    var done = !!st[key];
    var det = sd[key] || {};
    var extra = "";
    if (key === "s1") {
      extra = "教材补表：" + (det.e1_table ? "齐" : "待") + "｜校园迁移：" + (det.e2_campus ? "齐" : "待");
    } else if (key === "s2") {
      extra = "人获取判断：" + (det.e3_human ? "齐" : "待") + "｜装置与数据：" + (det.e4_device ? "齐" : "待");
    } else {
      var hasDraft = !!(det.e5_draft || det.e5_microwave);
      var hasLoop = !!(det.e6_two_processes || det.e6_loop);
      extra = "含反馈流程图：" + (hasDraft ? "齐" : "待") + "｜检测与比较核验：" + (hasLoop ? "齐" : "待");
    }
    return '<article class="ev-card">' +
      "<header><strong>" + esc(meta.label) + '</strong><span class="ev-mark ' + (done ? "ok" : "no") + '">' +
      (done ? "已核验" : "尚无核验") + "</span></header>" +
      '<div class="ev-bar"><i style="width:' + (done ? 100 : 0) + '%"></i></div>' +
      '<div class="ev-line"><span>要点</span><span>' + esc(meta.summary) + "</span></div>" +
      '<div class="ev-line"><span>明细</span><span>' + esc(extra) + "</span></div>" +
      "</article>";
  }).join("");

  var first = scoreOf(row, "first");
  var chips = [];
  if (first && first.goals) {
    ["G1", "G2", "G3"].forEach(function (g) {
      var gs = first.goals[g];
      if (gs) chips.push('<span class="ev-chip">' + g + " " + gs.correct + "/" + gs.total + "</span>");
    });
  }
  var ch = row.first_challenge;
  if (ch) {
    chips.push('<span class="ev-chip' + (ch.challenge_passed ? "" : " warn") + '">挑战 ' +
      ch.score + "/" + (ch.total || 4) + (ch.challenge_passed ? " 加分" : "") + "</span>");
  }
  if (row.reward_unlocked) {
    chips.push('<span class="ev-chip">奖励资格 ≥80%</span>');
  }
  var relics = (row.evidence && row.evidence.relics_used) || 0;
  chips.push('<span class="ev-chip' + (relics ? " warn" : "") + '">法宝 ' + relics + "/" + HINT_QUOTA + "</span>");
  chips.push('<span class="ev-chip">同步：' + esc(row.sync_state || "synced") + "</span>");
  if (row.assisted) chips.push('<span class="ev-chip warn">含支架/法宝支持</span>');
  if (row.guest) chips.push('<span class="ev-chip warn">访客测试号（不计入班级分母）</span>');

  return '<div class="evidence-detail"><div class="ev-cards s3">' + cards +
    '</div><div class="ev-chips">' + chips.join("") + "</div></div>";
}

function selectedKeys() {
  return Object.keys(state.selectedIds).filter(function (id) { return !!state.selectedIds[id]; });
}

function updateSelectionUI(shown) {
  var sel = selectedKeys();
  $("selectedBadge").innerHTML = "已勾选 <b>" + sel.length + "</b> 人";
  $("batchResetBtn").textContent = "重置已选学生 (" + sel.length + ")";
  $("batchResetBtn").disabled = sel.length === 0;
  $("clearSelectBtn").disabled = sel.length === 0;
  if ($("selectPageAll")) {
    var allChecked = shown.length > 0 && shown.every(function (r) { return !!state.selectedIds[r.student_id]; });
    $("selectPageAll").checked = allChecked;
    $("selectPageAll").disabled = shown.length === 0;
  }
}

function updateQuickSortButtons() {
  var active = state.sort.length === 1 ? (state.sort[0].key + ":" + (state.sort[0].direction === 1 ? "asc" : "desc")) : "";
  $$(".qsort-btn").forEach(function (btn) {
    var qs = btn.getAttribute("data-qsort") || "";
    btn.className = "qsort-btn" + (qs === active ? " on" : "");
  });
}

function renderTable() {
  var sorted = sortedStudents(state.students);
  var pages = Math.max(1, Math.ceil(sorted.length / state.pageSize));
  if (state.page >= pages) state.page = pages - 1;
  if (state.page < 0) state.page = 0;
  var start = state.page * state.pageSize;
  var shown = sorted.slice(start, start + state.pageSize);

  $("filterCount").innerHTML = "筛选 <b>" + state.filterCount + "</b> / " + state.denom + " 人";
  $("pageLabel").textContent = "第 " + (state.page + 1) + " / " + pages + " 页";
  $("prevPage").disabled = state.page <= 0;
  $("nextPage").disabled = state.page >= pages - 1;

  if (state.sort.length) {
    $("sortSummary").textContent = "当前排序：" + state.sort.map(function (s) {
      return (SORT_LABELS[s.key] || s.key) + (s.direction === 1 ? " ▲" : " ▼");
    }).join(" · ");
  } else {
    $("sortSummary").textContent = "当前排序：默认按班级＋学号";
  }

  $$("th button[data-sort]").forEach(function (btn) {
    var key = btn.getAttribute("data-sort");
    var found = null;
    for (var i = 0; i < state.sort.length; i++) {
      if (state.sort[i].key === key) { found = state.sort[i]; break; }
    }
    btn.className = found ? "sort-on" : "";
    var base = SORT_LABELS[key] || btn.textContent;
    var ind = found ? (found.direction === 1 ? "▲" : "▼") : "↕";
    btn.innerHTML = esc(base) + ' <span class="sort-ind">' + ind + "</span>";
  });
  updateQuickSortButtons();

  if (!shown.length) {
    $("rows").innerHTML = '<tr><td colspan="15" class="empty">当前筛选尚无符合记录</td></tr>';
    updateSelectionUI([]);
    return;
  }

  var rowById = {};
  shown.forEach(function (r) { rowById[r.student_id] = r; });

  var html = "";
  shown.forEach(function (r) {
    var st = stationsOf(r);
    var first = scoreOf(r, "first");
    var recent = scoreOf(r, "latest");
    var chal = r.first_challenge;
    var stCnt = stationCount(r);
    var relics = (r.evidence && r.evidence.relics_used) || 0;
    var open = !!state.openDetails[r.student_id];
    var checked = !!state.selectedIds[r.student_id];
    var absent = !r.logged_in && !first && !recent && stCnt === 0;

    function scoreCell(s) {
      if (!s) return '<span class="badge muted">暂未交</span>';
      return "<strong>" + s.score + "</strong> <small>/" + s.total + "</small>";
    }
    function stationCell(key) {
      if (absent) return '<span class="muted">—</span>';
      return statusTag(!!st[key], "齐", "待");
    }

    var passCell;
    if (!first) {
      passCell = '<span class="badge muted">暂未提交</span>';
    } else {
      passCell = first.passed
        ? '<span class="badge pass">达标</span>'
        : '<span class="badge fail">待加强</span>';
      if (r.reward_unlocked) {
        passCell += '<span class="badge reward">≥80%</span>';
      }
    }

    var chalCell = chal ? ("<strong>" + chal.score + "</strong><small>/" + (chal.total || 4) + "</small>") : '<span class="muted">—</span>';
    var nameDisplay = esc(r.display_name) + (r.guest ? ' <span class="badge muted">访客</span>' : "");

    html += '<tr class="' + (absent ? "absent " : "") + (checked ? "row-selected" : "") + '">' +
      '<td class="col-check"><input type="checkbox" class="row-check" data-sid="' + esc(r.student_id) + '"' + (checked ? " checked" : "") + ' aria-label="选择 ' + esc(r.display_name) + '"></td>' +
      '<td><span class="sid-cell">' + esc(r.student_id) + '</span><br><span class="cls-tag">' + esc(r.class_id) + " 班</span></td>" +
      "<td><strong>" + nameDisplay + "</strong></td>" +
      "<td>" + (r.logged_in ? '<span class="status-tag passed">已进</span>' : '<span class="muted">未进</span>') + "</td>" +
      "<td>" + stationCell("s1") + "</td>" +
      "<td>" + stationCell("s2") + "</td>" +
      "<td>" + stationCell("s3") + "</td>" +
      "<td>" + (absent ? '<span class="muted">—</span>' : ("<strong>" + stCnt + "</strong><small>/3</small>")) + "</td>" +
      "<td>" + (absent ? '<span class="muted">—</span>' : (relics + "<small>/" + HINT_QUOTA + "</small>")) + "</td>" +
      "<td>" + scoreCell(first) + "</td>" +
      "<td>" + scoreCell(recent) + "</td>" +
      "<td>" + chalCell + "</td>" +
      "<td>" + passCell + "</td>" +
      '<td class="time-cell">' + esc(shortTime(r.last_active_at)) + "</td>" +
      '<td class="ops-cell">' +
        (absent ? '<span class="muted">—</span>' :
          '<button type="button" class="ev-toggle" data-ev="' + esc(r.student_id) + '">' + (open ? "收起" : "证据") + "</button>") +
        '<button type="button" class="btn-danger xs row-reset" data-reset="' + esc(r.student_id) + '"' + (absent ? ' title="无课堂档案"' : "") + ">重置</button>" +
      "</td></tr>";

    if (open && !absent) {
      html += '<tr class="ev-row"><td colspan="15">' + evidenceHTML(r) + "</td></tr>";
    }
  });
  $("rows").innerHTML = html;

  $$("#rows .ev-toggle").forEach(function (btn) {
    btn.onclick = function () {
      var id = btn.getAttribute("data-ev");
      if (state.openDetails[id]) delete state.openDetails[id];
      else state.openDetails[id] = true;
      renderTable();
    };
  });

  $$("#rows .row-check").forEach(function (cb) {
    cb.onchange = function () {
      var id = cb.getAttribute("data-sid");
      if (cb.checked) state.selectedIds[id] = true;
      else delete state.selectedIds[id];
      renderTable();
    };
  });

  $$("#rows .row-reset").forEach(function (btn) {
    btn.onclick = function () {
      var id = btn.getAttribute("data-reset");
      var row = rowById[id];
      openResetModal([row || { student_id: id, display_name: id, class_id: "" }]);
    };
  });

  updateSelectionUI(shown);
}

function findStudentMap() {
  var m = {};
  state.students.forEach(function (r) { m[r.student_id] = r; });
  return m;
}

function openResetModal(list) {
  if (!list || !list.length) return;
  state.resetReturnFocus = document.activeElement || null;
  state.pendingResetList = list;
  $("resetModalList").innerHTML = list.map(function (r) {
    return '<span class="modal-stu-pill">' + esc(r.display_name || r.student_id) + " (" + esc(r.student_id) + ")</span>";
  }).join("");
  $("resetConfirmBtn").disabled = false;
  $("resetConfirmBtn").textContent = "确认清空 " + list.length + " 名学生记录";
  $("resetModal").hidden = false;
  if ($("resetCancelBtn")) $("resetCancelBtn").focus();
}

function closeResetModal() {
  $("resetModal").hidden = true;
  state.pendingResetList = [];
  var back = state.resetReturnFocus;
  state.resetReturnFocus = null;
  if (back && typeof back.focus === "function" && document.body.contains(back)) {
    try { back.focus(); } catch (_e) {}
  }
}

function executeReset() {
  var list = state.pendingResetList || [];
  if (!list.length) return;
  var ids = list.map(function (r) { return r.student_id; });
  $("resetConfirmBtn").disabled = true;
  $("resetConfirmBtn").textContent = "正在重置…";
  postJSON("/api/teacher/reset-students", { student_ids: ids }, function (err) {
    if (err) {
      $("resetConfirmBtn").disabled = false;
      $("resetConfirmBtn").textContent = "重试确认清空";
      notice("重置学生数据失败：" + err.message, true);
      return;
    }
    ids.forEach(function (id) {
      delete state.selectedIds[id];
      delete state.openDetails[id];
    });
    closeResetModal();
    var names = list.slice(0, 3).map(function (r) { return (r.display_name || r.student_id) + "(" + r.student_id + ")"; }).join("、");
    var tail = list.length > 3 ? (" 等 " + list.length + " 人") : "";
    notice("已成功重置 " + names + tail + " 的课堂记录（已自动备份快照）；请提醒相关学生刷新浏览器页面重新进入。");
    loadAll(true, true);
  });
}

function studentQuery() {
  return [
    "class_id=" + encodeURIComponent($("filterClass").value),
    "name=" + encodeURIComponent(($("filterName").value || "").trim()),
    "goal=" + encodeURIComponent($("filterGoal").value),
    "evidence=" + encodeURIComponent($("filterEvidence").value),
    "support=" + encodeURIComponent($("filterSupport").value),
    "status=" + encodeURIComponent($("filterStatus").value),
    "band=" + encodeURIComponent($("filterBand").value)
  ].join("&");
}

function loadAll(keepPage, keepNotice) {
  if (!keepPage) state.page = 0;
  var req = ++state.request;
  var overviewClass = $("classSelect").value;
  if (!keepNotice) notice("");
  xhrGet("/api/teacher/overview?class_id=" + encodeURIComponent(overviewClass), function (err, data) {
    if (req !== state.request) return;
    if (err) {
      notice("数据读取失败：" + err.message + "。请确认 server.py 正在运行。", true);
      return;
    }
    var o = data.overview;
    state.overview = o;
    if ($("classSelect").options.length <= 1 && o.classes) {
      var cur = $("classSelect").value;
      var fcur = $("filterClass").value;
      fillClassOptions(o.classes);
      $("classSelect").value = cur;
      $("filterClass").value = fcur;
    }

    xhrGet("/api/teacher/students?class_id=" + encodeURIComponent(overviewClass) + "&evidence=all&status=all",
      function (errAll, allData) {
        if (req !== state.request) return;
        var allRows = (!errAll && allData && allData.students) ? allData.students : [];
        renderOverview(o, allRows);

        xhrGet("/api/teacher/students?" + studentQuery(), function (err2, sdata) {
          if (req !== state.request) return;
          if (err2) {
            notice("明细读取失败：" + err2.message, true);
            return;
          }
          state.students = sdata.students || [];
          state.filterCount = sdata.count != null ? sdata.count : state.students.length;
          renderTable();
        });
      });
  });
}

function changeExam(closed) {
  var cid = $("classSelect").value;
  if (!cid) {
    notice("请先在右上角选择具体班级再开关考核。", true);
    return;
  }
  $("closeExam").disabled = true;
  $("openExam").disabled = true;
  postJSON("/api/teacher/exam-close", { class_id: cid, closed: !!closed }, function (err, data) {
    $("closeExam").disabled = false;
    $("openExam").disabled = false;
    if (err) {
      notice("更改考核状态失败：" + err.message, true);
      return;
    }
    state.examClosed[cid] = !!(data && data.closed);
    updateAssessmentUI();
    notice(cid + " 班考核已" + (state.examClosed[cid] ? "关闭" : "开放") + "。");
    loadAll(true, true);
  });
}

function bind() {
  $("classSelect").onchange = function () {
    if (state.syncingFilters) return;
    syncClassSelects("classSelect", $("classSelect").value);
    loadAll(false);
  };
  $("filterClass").onchange = function () {
    if (state.syncingFilters) return;
    syncClassSelects("filterClass", $("filterClass").value);
    loadAll(false);
  };
  ["filterGoal", "filterEvidence", "filterSupport", "filterStatus", "filterBand"].forEach(function (id) {
    $(id).onchange = function () { state.page = 0; loadAll(true); };
  });
  var typing;
  $("filterName").oninput = function () {
    clearTimeout(typing);
    typing = setTimeout(function () { state.page = 0; loadAll(true); }, 250);
  };

  $("clearFiltersBtn").onclick = function () {
    $("filterName").value = "";
    $("filterGoal").value = "";
    $("filterEvidence").value = "all";
    $("filterSupport").value = "all";
    $("filterStatus").value = "all";
    $("filterBand").value = "all";
    syncClassSelects("classSelect", $("classSelect").value);
    state.page = 0;
    loadAll(true);
  };

  $$("[data-score-kind]").forEach(function (btn) {
    btn.onclick = function () {
      state.scoreKind = btn.getAttribute("data-score-kind");
      $$("[data-score-kind]").forEach(function (b) {
        b.className = b.getAttribute("data-score-kind") === state.scoreKind ? "on" : "";
      });
      loadAll(true, true);
    };
  });

  $$("th button[data-sort]").forEach(function (btn) {
    btn.onclick = function (ev) {
      var key = btn.getAttribute("data-sort");
      var defaultDir = (key === "student_id" || key === "name") ? 1 : -1;
      var found = null;
      for (var i = 0; i < state.sort.length; i++) {
        if (state.sort[i].key === key) { found = state.sort[i]; break; }
      }
      if (ev && ev.shiftKey) {
        if (found) found.direction *= -1;
        else state.sort.push({ key: key, direction: defaultDir });
      } else {
        if (found && state.sort.length === 1) {
          found.direction *= -1;
        } else {
          state.sort = [{ key: key, direction: defaultDir }];
        }
      }
      renderTable();
    };
  });

  $$(".qsort-btn").forEach(function (btn) {
    btn.onclick = function () {
      var spec = (btn.getAttribute("data-qsort") || "").split(":");
      if (!spec[0]) return;
      state.sort = [{ key: spec[0], direction: spec[1] === "asc" ? 1 : -1 }];
      state.page = 0;
      renderTable();
    };
  });

  $("selectPageAll").onchange = function () {
    var on = $("selectPageAll").checked;
    var sorted = sortedStudents(state.students);
    var start = state.page * state.pageSize;
    var shown = sorted.slice(start, start + state.pageSize);
    shown.forEach(function (r) {
      if (on) state.selectedIds[r.student_id] = true;
      else delete state.selectedIds[r.student_id];
    });
    renderTable();
  };

  $("clearSelectBtn").onclick = function () {
    state.selectedIds = {};
    renderTable();
  };

  $("batchResetBtn").onclick = function () {
    var ids = selectedKeys();
    if (!ids.length) return;
    var m = findStudentMap();
    var list = ids.map(function (id) { return m[id] || { student_id: id, display_name: id }; });
    openResetModal(list);
  };

  $("resetCancelBtn").onclick = closeResetModal;
  $("resetModalClose").onclick = closeResetModal;
  $("resetConfirmBtn").onclick = executeReset;
  $("resetModal").onclick = function (ev) {
    if (ev.target === $("resetModal")) closeResetModal();
  };
  document.addEventListener("keydown", function (ev) {
    if (ev.key === "Escape" && $("resetModal") && !$("resetModal").hidden) {
      ev.preventDefault();
      closeResetModal();
    }
  });

  $("pageSizeSelect").onchange = function () {
    state.pageSize = parseInt($("pageSizeSelect").value, 10) || 40;
    state.page = 0;
    renderTable();
  };

  $("clearSort").onclick = function () { state.sort = []; renderTable(); };
  $("prevPage").onclick = function () { state.page -= 1; renderTable(); };
  $("nextPage").onclick = function () { state.page += 1; renderTable(); };
  $("refreshBtn").onclick = function () { loadAll(true); };
  $("closeExam").onclick = function () { changeExam(true); };
  $("openExam").onclick = function () { changeExam(false); };
}

function init() {
  bind();
  xhrGet("/api/teacher/overview", function (err, data) {
    if (!err && data && data.overview && data.overview.classes) {
      fillClassOptions(data.overview.classes);
      if (data.overview.classes.length) {
        $("classSelect").value = data.overview.classes[0];
        $("filterClass").value = data.overview.classes[0];
        updateExportHref();
      }
    }
    loadAll(false);
  });
  setInterval(function () { loadAll(true, true); }, 15000);
}

init();
