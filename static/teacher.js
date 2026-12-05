(function () {
  var data = { students: [], denominators: {} };
  var sortKey = "classId";
  var sortDir = 1;
  var CLASSES = ["601","602","603","604","605","606"];
  function $(id) { return document.getElementById(id); }
  function load() {
    fetch("/api/teacher", { cache: "no-store" })
      .then(function (r) { return r.json(); })
      .then(function (payload) {
        data = payload;
        renderOverview();
        renderTable();
      });
  }
  function renderOverview() {
    var box = $("overview");
    box.innerHTML = "";
    var dens = data.denominators || {};
    CLASSES.forEach(function (cid) {
      var rows = (data.students || []).filter(function (s) { return s.classId === cid && !s.guest; });
      var passed = rows.filter(function (s) { return s.knowledgePassed; }).length;
      var examed = rows.filter(function (s) { return !s.absent; }).length;
      var hints = rows.reduce(function (n, s) { return n + (s.hintUsed || 0); }, 0);
      var el = document.createElement("div");
      el.className = "pill";
      el.innerHTML = "<span>" + cid + "（分母 " + (dens[cid] || "?") + "）</span><b>" + passed + " / " + (dens[cid] || "?") + " 达标</b><span>已完卷 " + examed + "，法宝使用 " + hints + "</span>";
      box.appendChild(el);
    });
  }
  function scoreLabel(row, field) {
    if (row.absent || row[field] == null || row[field] === "") return "未考／尚无证据";
    return String(row[field]);
  }
  function passLabel(row, field) {
    if (row.absent) return "未考／尚无证据";
    return row[field] ? "是" : "否";
  }
  function station(row, id) {
    return row.stations && row.stations[id] ? "过" : "—";
  }
  function filtered() {
    var cid = $("f-class").value;
    var name = ($("f-name").value || "").trim();
    var score = $("f-score").value;
    return (data.students || []).filter(function (s) {
      if (cid && s.classId !== cid) return false;
      if (name && String(s.displayName || "").indexOf(name) === -1) return false;
      if (score === "pass" && !s.knowledgePassed) return false;
      if (score === "reward" && !s.rewardEligible) return false;
      if (score === "fail" && (s.absent || s.knowledgePassed)) return false;
      if (score === "absent" && !s.absent) return false;
      return true;
    });
  }
  function val(row, key) {
    if (key === "s1") return row.stations && row.stations.station1 ? 1 : 0;
    if (key === "s2") return row.stations && row.stations.station2 ? 1 : 0;
    if (key === "s3") return row.stations && row.stations.station3 ? 1 : 0;
    if (key === "baseSort") return row.absent ? -1 : Number(row.baseCorrect);
    if (key === "challengeSort") return row.absent ? -1 : Number(row.challengeCorrect);
    if (key === "knowledgePassed") return row.absent ? -1 : (row.knowledgePassed ? 1 : 0);
    if (key === "rewardEligible") return row.rewardEligible ? 1 : 0;
    return row[key];
  }
  function renderTable() {
    var rows = filtered().slice();
    rows.sort(function (a, b) {
      if (a.absent !== b.absent) return a.absent ? 1 : -1;
      var av = val(a, sortKey), bv = val(b, sortKey);
      if (av == null) av = "";
      if (bv == null) bv = "";
      if (av < bv) return -1 * sortDir;
      if (av > bv) return 1 * sortDir;
      return String(a.displayName || "").localeCompare(String(b.displayName || ""), "zh");
    });
    var tb = document.querySelector("#grid tbody");
    tb.innerHTML = "";
    rows.forEach(function (s) {
      var tr = document.createElement("tr");
      if (s.absent) tr.className = "miss";
      var cells = [
        s.classId || "",
        (s.displayName || "") + (s.guest ? "（名单外）" : ""),
        station(s, "station1"),
        station(s, "station2"),
        station(s, "station3"),
        scoreLabel(s, "baseCorrect"),
        scoreLabel(s, "challengeCorrect"),
        passLabel(s, "knowledgePassed"),
        s.rewardEligible ? "是" : "否",
        String(s.hintUsed || 0) + " / 5",
        s.latestAt || ""
      ];
      cells.forEach(function (c, i) {
        var td = document.createElement("td");
        if (s.absent && (i === 5 || i === 6 || i === 7)) td.className = "absent";
        td.textContent = c;
        tr.appendChild(td);
      });
      tb.appendChild(tr);
    });
  }
  document.querySelectorAll("th[data-key]").forEach(function (th) {
    th.addEventListener("click", function () {
      var key = th.getAttribute("data-key");
      if (sortKey === key) sortDir *= -1;
      else { sortKey = key; sortDir = 1; }
      renderTable();
    });
  });
  ["f-class", "f-name", "f-score"].forEach(function (id) {
    $(id).addEventListener("input", renderTable);
    $(id).addEventListener("change", renderTable);
  });
  $("reload").addEventListener("click", load);
  load();
  setInterval(load, 8000);
})();
