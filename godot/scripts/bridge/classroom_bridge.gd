extends Node

signal request_failed(message: String)
signal state_sync_finished(ok: bool)

var _http: HTTPRequest
## Serial queue so concurrent callers do not hit HTTPRequest busy.
var _queue: Array = []  # [{method, path, body, cb}]
var _busy: bool = false
var _inflight_cb: Callable = Callable()
var _origin_cache: String = ""


func _ready() -> void:
	_http = HTTPRequest.new()
	add_child(_http)
	_http.request_completed.connect(_on_http)
	if OS.has_feature("web"):
		_install_js()
		_refresh_origin()


func api_base() -> String:
	# Web: Godot HTTPRequest needs absolute URL (scheme + host). Relative /api/* never leaves the client.
	if OS.has_feature("web"):
		if _origin_cache == "":
			_refresh_origin()
		return _origin_cache
	var env := OS.get_environment("G6L11_API")
	return env if env != "" else "http://127.0.0.1:0"


func _refresh_origin() -> void:
	if not OS.has_feature("web"):
		return
	if JavaScriptBridge.has_method("eval"):
		var origin: Variant = JavaScriptBridge.eval("window.location.origin", true)
		var s := str(origin).strip_edges()
		if s != "" and s != "null" and s != "undefined" and s.begins_with("http"):
			_origin_cache = s
			return
	_origin_cache = ""


func _install_js() -> void:
	if not JavaScriptBridge.has_method("eval"):
		return
	JavaScriptBridge.eval("window.G6L11Classroom && (window.G6L11Classroom._godotReady = true);", true)


func login(class_id: String, student_id: String, display_name: String = "", guest: bool = false) -> void:
	var body := {"classId": class_id, "studentId": student_id, "displayName": display_name, "guest": guest}
	_enqueue("POST", "/api/login", body, Callable(self, "_on_login"))


func refresh() -> void:
	_enqueue("GET", "/api/state", {}, Callable(self, "_on_state"))


func mark_intro() -> void:
	_enqueue("POST", "/api/intro", {}, Callable(self, "_on_state"))


func report_station(station: String, payload: Dictionary) -> void:
	_enqueue("POST", "/api/station", {"station": station, "payload": payload}, Callable(self, "_on_state"))


func reset_station(station: String) -> void:
	_enqueue("POST", "/api/station/reset", {"station": station}, Callable(self, "_on_state"))


func use_hint(station: String, misses: int) -> void:
	_enqueue("POST", "/api/hint", {"station": station, "misses": misses}, Callable(self, "_on_hint"))


func exam_paper(challenge: bool) -> void:
	var q := "/api/exam?challenge=" + ("1" if challenge else "0")
	_enqueue("GET", q, {}, Callable(self, "_on_exam"))


func submit_exam(responses: Dictionary, completed: bool = true) -> void:
	_enqueue("POST", "/api/exam/submit", {"responses": responses, "completed": completed}, Callable(self, "_on_state"))


func redeem(item_id: String) -> void:
	_enqueue("POST", "/api/redeem", {"itemId": item_id}, Callable(self, "_on_redeem"))


func fetch_roster(class_id: String) -> void:
	var q := "/api/roster"
	if class_id != "":
		q += "?classId=" + class_id
	_enqueue("GET", q, {}, Callable(self, "_on_roster"))


func fetch_config() -> void:
	_enqueue("GET", "/api/config", {}, Callable(self, "_on_config"))


func _enqueue(method: String, path: String, body: Dictionary, cb: Callable) -> void:
	_queue.append({"method": method, "path": path, "body": body, "cb": cb})
	_pump()


func _pump() -> void:
	if _busy or _queue.is_empty():
		return
	if OS.has_feature("web") and _origin_cache == "":
		_refresh_origin()
		if _origin_cache == "":
			request_failed.emit("无法取得页面地址")
			_queue.clear()
			return
	_busy = true
	var job: Dictionary = _queue.pop_front()
	_inflight_cb = job.get("cb", Callable())
	var method := str(job.get("method", "GET"))
	var path := str(job.get("path", "/"))
	var body: Dictionary = job.get("body", {})
	var url := api_base() + path
	var headers := PackedStringArray(["Content-Type: application/json"])
	if GameState.token != "":
		headers.append("X-Token: " + GameState.token)
	var raw := "" if method == "GET" else JSON.stringify(body)
	var err := _http.request(url, headers, HTTPClient.METHOD_GET if method == "GET" else HTTPClient.METHOD_POST, raw)
	if err != OK:
		var failed_cb := _inflight_cb
		_busy = false
		_inflight_cb = Callable()
		request_failed.emit("请求失败")
		if _is_state_cb(failed_cb):
			state_sync_finished.emit(false)
		_pump()


func _on_http(_result: int, code: int, _headers: PackedStringArray, raw: PackedByteArray) -> void:
	var cb: Callable = _inflight_cb
	_inflight_cb = Callable()
	_busy = false
	var text := raw.get_string_from_utf8()
	var parsed: Variant = JSON.parse_string(text)
	if code >= 400 or typeof(parsed) != TYPE_DICTIONARY:
		var msg := "请求失败"
		if typeof(parsed) == TYPE_DICTIONARY and (parsed as Dictionary).has("error"):
			msg = str((parsed as Dictionary)["error"])
		request_failed.emit(msg)
		if _is_state_cb(cb):
			state_sync_finished.emit(false)
		_pump()
		return
	if cb.is_valid():
		cb.call(parsed)
	if _is_state_cb(cb):
		state_sync_finished.emit(true)
	_pump()


func _is_state_cb(cb: Callable) -> bool:
	return cb == Callable(self, "_on_login") or cb == Callable(self, "_on_state")


func _on_login(data: Dictionary) -> void:
	GameState.apply_server(data)


func _on_state(data: Dictionary) -> void:
	GameState.apply_server(data)


func _on_hint(data: Dictionary) -> void:
	if data.get("ok", false):
		GameState.hint_remaining = int(data.get("hintRemaining", GameState.hint_remaining))
		GameState.hint_used = int(data.get("hintUsed", GameState.hint_used))
		GameState.hint_changed.emit()
	get_tree().call_group("g6l11_ui", "show_hint", data)


func _on_exam(data: Dictionary) -> void:
	get_tree().call_group("g6l11_ui", "on_exam_paper", data)


func _on_roster(data: Dictionary) -> void:
	get_tree().call_group("g6l11_ui", "on_roster", data)


func _on_redeem(data: Dictionary) -> void:
	get_tree().call_group("g6l11_ui", "on_redeem", data)


func _on_config(data: Dictionary) -> void:
	GameState.config = data
	get_tree().call_group("g6l11_ui", "on_config", data)
