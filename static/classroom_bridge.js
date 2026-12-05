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
