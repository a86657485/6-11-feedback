/* 纸船闯关榜（独立挂件，不改 game.js / game.css，便于跟随上游升级）
 * 用法：index.html 里加一行 <script src="leaderboard.js" defer></script>
 * 排名口径与服务端 /api/reward/leaderboard 一致：通关关数 → 累计灯数 → 学习积分 → 先到
 */
(function () {
  "use strict";

  var TOTAL_LEVELS = 10;

  var css =
    ".g6-board-btn{position:fixed;right:14px;bottom:14px;z-index:45;padding:10px 18px;" +
    "border:1px solid #d19e60;border-radius:12px;background:#1b2b40;color:#ffe5b0;" +
    "font:700 16px/1 'PingFang SC','Microsoft YaHei',sans-serif;letter-spacing:.06em;" +
    "cursor:pointer;box-shadow:0 6px 18px rgba(2,12,30,.5)}" +
    ".g6-board-btn:hover{background:#24384f}" +
    ".g6-board{position:fixed;inset:0;z-index:60;display:flex;align-items:center;" +
    "justify-content:center;padding:20px;background:rgba(8,18,32,.72)}" +
    ".g6-board[hidden]{display:none!important}" +
    ".g6-board-card{width:min(100%,560px);max-height:min(86vh,720px);display:flex;" +
    "flex-direction:column;padding:22px 22px 14px;border:1px solid rgba(209,158,96,.6);" +
    "border-radius:19px;background:rgba(20,39,59,.97);box-shadow:0 18px 42px rgba(1,9,21,.6);" +
    "color:#ffefd5;font-family:'PingFang SC','Microsoft YaHei',sans-serif}" +
    ".g6-board-head{display:flex;align-items:flex-start;justify-content:space-between;gap:14px}" +
    ".g6-board-head h2{margin:0;font-size:24px;color:#ffe5b0;letter-spacing:.08em}" +
    ".g6-board-sub{margin:6px 0 0;font-size:14px;color:#a9bccd}" +
    ".g6-board-close{flex:none;width:40px;height:40px;border:1px solid #46546b;border-radius:10px;" +
    "background:#16253a;color:#ffefd5;font-size:22px;line-height:1;cursor:pointer}" +
    ".g6-board-close:hover{background:#22354c}" +
    ".g6-board-list{list-style:none;margin:16px 0 0;padding:0;overflow-y:auto}" +
    ".g6-board-list li{display:grid;grid-template-columns:44px 1fr auto;align-items:center;" +
    "gap:12px;padding:11px 12px;margin-bottom:7px;border:1px solid #2f4055;border-radius:12px;" +
    "background:#16253a}" +
    ".g6-board-list li.top1{border-color:#ffcd77;background:#2a3a2f}" +
    ".g6-board-list li.top2{border-color:#c9d4dc}" +
    ".g6-board-list li.top3{border-color:#c9915f}" +
    ".g6-rank{font-size:19px;font-weight:800;color:#ffcd77;text-align:center}" +
    ".g6-name{font-size:17px;font-weight:700}" +
    ".g6-name small{font-size:12px;font-weight:500;color:#93a7ba;margin-left:6px}" +
    ".g6-score{text-align:right}" +
    ".g6-score b{display:block;font-size:19px;color:#ffcd77}" +
    ".g6-score span{font-size:12px;color:#a9bccd}" +
    ".g6-board-empty{margin:18px 0 6px;font-size:15px;color:#a9bccd;text-align:center}";

  function addStyle() {
    var el = document.createElement("style");
    el.textContent = css;
    document.head.appendChild(el);
  }

  function esc(v) {
    return String(v == null ? "" : v).replace(/[&<>"']/g, function (c) {
      return { "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c];
    });
  }

  function build() {
    var btn = document.createElement("button");
    btn.type = "button";
    btn.id = "g6-board-btn";
    btn.className = "g6-board-btn";
    btn.textContent = "榜单";

    var panel = document.createElement("section");
    panel.id = "g6-board-panel";
    panel.className = "g6-board";
    panel.hidden = true;
    panel.setAttribute("aria-label", "纸船闯关榜");
    panel.innerHTML =
      '<div class="g6-board-card">' +
      '<div class="g6-board-head"><div><h2>纸船闯关榜</h2>' +
      '<p class="g6-board-sub" id="g6-board-sub">按通关关数排名，同关数比点亮灯数</p></div>' +
      '<button type="button" class="g6-board-close" id="g6-board-close" aria-label="关闭榜单">×</button></div>' +
      '<ol class="g6-board-list" id="g6-board-list"></ol>' +
      '<p class="g6-board-empty" id="g6-board-empty" hidden>还没有人上船。点亮第一盏灯，就能上榜。</p>' +
      "</div>";

    document.body.appendChild(btn);
    document.body.appendChild(panel);
    return { btn: btn, panel: panel };
  }

  function render(data) {
    var list = document.getElementById("g6-board-list");
    var empty = document.getElementById("g6-board-empty");
    var sub = document.getElementById("g6-board-sub");
    var rows = (data && data.rows) || [];
    list.innerHTML = "";
    empty.hidden = rows.length > 0;
    if (!rows.length) empty.textContent = "还没有人上船。点亮第一盏灯，就能上榜。";
    var doneCount = rows.filter(function (r) { return (r.max_cleared_level || 0) >= TOTAL_LEVELS; }).length;
    sub.textContent = rows.length
      ? "按通关关数排名 · " + (data.participants || rows.length) + " 人上船 · " +
        doneCount + " 人通关（前 " + rows.length + " 名内）"
      : "按通关关数排名，同关数比点亮灯数";
    rows.forEach(function (r) {
      var li = document.createElement("li");
      if (r.rank === 1) li.className = "top1";
      else if (r.rank === 2) li.className = "top2";
      else if (r.rank === 3) li.className = "top3";
      var lv = r.max_cleared_level || 0;
      var done = lv >= TOTAL_LEVELS;
      li.innerHTML =
        '<span class="g6-rank">' + r.rank + "</span>" +
        '<span class="g6-name">' + esc(r.display_name) + " <small>" + esc(r.class_id) + "</small></span>" +
        '<span class="g6-score"><b>' + (r.total_lights || 0) + " 盏</b><span>第 " +
        lv + " / " + TOTAL_LEVELS + " 关" + (done ? " · 已通关" : "") + "</span></span>";
      list.appendChild(li);
    });
  }

  function load() {
    var list = document.getElementById("g6-board-list");
    var empty = document.getElementById("g6-board-empty");
    list.innerHTML = "";
    empty.hidden = false;
    empty.textContent = "正在读取榜单…";
    fetch("/api/reward/leaderboard?limit=10", { credentials: "same-origin" })
      .then(function (resp) {
        if (!resp.ok) throw new Error("http " + resp.status);
        return resp.json();
      })
      .then(render)
      .catch(function () {
        empty.hidden = false;
        empty.textContent = "榜单暂时读不到，过一会儿再点一次。";
      });
  }

  function init() {
    addStyle();
    var ui = build();
    var close = document.getElementById("g6-board-close");

    function openPanel() {
      ui.panel.hidden = false;
      load();
      if (close) close.focus();
    }
    function closePanel() {
      ui.panel.hidden = true;
      ui.btn.focus();
    }

    ui.btn.addEventListener("click", openPanel);
    if (close) close.addEventListener("click", closePanel);
    ui.panel.addEventListener("click", function (ev) {
      if (ev.target === ui.panel) closePanel();
    });
    document.addEventListener("keydown", function (ev) {
      if (ev.key === "Escape" && !ui.panel.hidden) {
        ev.preventDefault();
        closePanel();
      }
    });
  }

  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", init);
  } else {
    init();
  }
})();
