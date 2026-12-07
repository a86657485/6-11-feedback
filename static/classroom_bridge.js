/**
 * G6L11Classroom — Godot JavaScriptBridge counterpart.
 * Student pages must never expose a teacher-dashboard entry.
 */
(function (global) {
  var handlers = {};
  var token = null;
  function emit(ev, data) {
    (handlers[ev] || []).forEach(function (fn) {
      try { fn(data); } catch (err) { console.error("[G6L11Classroom]", ev, err); }
    });
  }
  function request(method, path, body) {
    var headers = { "Content-Type": "application/json" };
    if (token) headers["X-Token"] = token;
    return fetch(path, {
      method: method,
      headers: headers,
      cache: "no-store",
      body: body ? JSON.stringify(body) : undefined
    }).then(function (res) {
      return res.json().then(function (payload) {
        if (!res.ok) throw new Error((payload && payload.error) || ("http " + res.status));
        return payload;
      });
    });
  }
  function openBoatPreview() {
    var doc = global.document;
    if (!doc || !doc.body) return false;
    if (doc.getElementById("g6l11-boat-preview")) return true;

    var dialog = doc.createElement("dialog");
    if (typeof dialog.showModal !== "function") return false;
    dialog.id = "g6l11-boat-preview";
    dialog.setAttribute("aria-labelledby", "g6l11-boat-title");
    dialog.style.cssText = "box-sizing:border-box;display:flex;flex-direction:column;inset:0;width:100%;height:100%;max-width:none;max-height:none;margin:0;padding:0;border:0;background:#101a2c;color:#ffefd5;overflow:hidden;";

    var toolbar = doc.createElement("header");
    toolbar.style.cssText = "flex:none;display:flex;justify-content:space-between;align-items:center;gap:12px;padding:8px 16px;background:#1b2b40;font:16px sans-serif;";
    var title = doc.createElement("strong");
    title.id = "g6l11-boat-title";
    title.textContent = "纸船抢灯 · 结课试玩";
    var closeButton = doc.createElement("button");
    closeButton.id = "g6l11-boat-return";
    closeButton.type = "button";
    closeButton.textContent = "返回课堂";
    closeButton.style.cssText = "min-height:40px;padding:4px 12px;border:1px solid #edbd72;border-radius:7px;background:#ffe0a5;color:#301e18;cursor:pointer;font:inherit;white-space:nowrap;";
    toolbar.appendChild(title);
    toolbar.appendChild(closeButton);

    var frame = doc.createElement("iframe");
    frame.id = "g6l11-boat-frame";
    frame.title = "纸船抢灯小游戏";
    frame.referrerPolicy = "no-referrer";
    frame.style.cssText = "flex:1;min-height:0;width:100%;border:0;background:#101a2c;";

    function closePreview() {
      if (!dialog.parentNode) return;
      if (dialog.open) dialog.close();
      dialog.parentNode.removeChild(dialog);
      var canvas = doc.getElementById("canvas");
      if (canvas) canvas.focus();
    }
    closeButton.addEventListener("click", closePreview);
    dialog.addEventListener("cancel", function (event) {
      event.preventDefault();
      closePreview();
    });
    frame.addEventListener("load", function () {
      if (!frame.contentDocument) return;
      frame.contentDocument.addEventListener("keydown", function (event) {
        if (event.key !== "Escape") return;
        event.preventDefault();
        closePreview();
      });
    });
    frame.src = "/static/reward-boat/index.html";
    dialog.appendChild(toolbar);
    dialog.appendChild(frame);
    doc.body.appendChild(dialog);
    try {
      dialog.showModal();
    } catch (error) {
      dialog.parentNode.removeChild(dialog);
      return false;
    }
    closeButton.focus();
    return true;
  }
  var api = {
    _godotReady: false,
    on: function (ev, fn) { (handlers[ev] = handlers[ev] || []).push(fn); },
    emit: emit,
    setToken: function (value) { token = value; },
    getToken: function () { return token; },
    login: function (payload) {
      return request("POST", "/api/login", payload).then(function (data) {
        token = data.token;
        emit("app:session", data);
        return data;
      });
    },
    refreshState: function () { return request("GET", "/api/state").then(function (s) { emit("app:state", s); return s; }); },
    markIntro: function () { return request("POST", "/api/intro", {}); },
    reportStation: function (station, payload) { return request("POST", "/api/station", { station: station, payload: payload }); },
    resetStation: function (station) { return request("POST", "/api/station/reset", { station: station }); },
    useHint: function (station, misses) { return request("POST", "/api/hint", { station: station, misses: misses || 1 }); },
    examPaper: function (challenge) {
      return fetch("/api/exam?challenge=" + (challenge ? "1" : "0"), {
        headers: { "X-Token": token || "" },
        cache: "no-store"
      }).then(function (r) { return r.json(); });
    },
    submitExam: function (responses, completed) {
      return request("POST", "/api/exam/submit", { responses: responses, completed: completed !== false });
    },
    openBoatPreview: openBoatPreview,
    rewardEvent: function (progress) { return request("POST", "/api/reward/event", { progress: progress }); },
    redeem: function (itemId) { return request("POST", "/api/redeem", { itemId: itemId }); },
    roster: function (classId) {
      return fetch("/api/roster" + (classId ? ("?classId=" + encodeURIComponent(classId)) : ""), { cache: "no-store" })
        .then(function (r) { return r.json(); });
    },
    config: function () { return fetch("/api/config", { cache: "no-store" }).then(function (r) { return r.json(); }); }
  };
  global.G6L11Classroom = api;
})(typeof window !== "undefined" ? window : globalThis);
