extends Node

signal request_failed(message: String)

var _http: HTTPRequest
var _pending: Array = []


func _ready() -> void:
	_http = HTTPRequest.new()
	add_child(_http)
	_http.request_completed.connect(_on_http)
	if OS.has_feature("web"):
		_install_js()


func api_base() -> String:
	if OS.has_feature("web"):
		return ""
	var env := OS.get_environment("G6L11_API")
	return env if env != "" else "http://127.0.0.1:0"


func _install_js() -> void:
	if not JavaScriptBridge.has_method("eval"):
		return
	JavaScriptBridge.eval("window.G6L11Classroom && (window.G6L11Classroom._godotReady = true);", true)


func login(class_id: String, student_id: String, display_name: String = "", guest: bool = false) -> void:
	var body := {"classId": class_id, "studentId": student_id, "displayName": display_name, "guest": guest}
	_call("POST", "/api/login", body, Callable(self, "_on_login"))


func refresh() -> void:
	_call("GET", "/api/state", {}, Callable(self, "_on_state"))


func mark_intro() -> void:
	_call("POST", "/api/intro", {}, Callable(self, "_on_state"))


func report_station(station: String, payload: Dictionary) -> void:
	_call("POST", "/api/station", {"station": station, "payload": payload}, Callable(self, "_on_state"))


func reset_station(station: String) -> void:
	_call("POST", "/api/station/reset", {"station": station}, Callable(self, "_on_state"))


func use_hint(station: String, misses: int) -> void:
	_call("POST", "/api/hint", {"station": station, "misses": misses}, Callable(self, "_on_hint"))


func exam_paper(challenge: bool) -> void:
	var q := "/api/exam?challenge=" + ("1" if challenge else "0")
	_call("GET", q, {}, Callable(self, "_on_exam"))


func submit_exam(responses: Dictionary, completed: bool = true) -> void:
	_call("POST", "/api/exam/submit", {"responses": responses, "completed": completed}, Callable(self, "_on_state"))


func redeem(item_id: String) -> void:
	_call("POST", "/api/redeem", {"itemId": item_id}, Callable(self, "_on_redeem"))


func fetch_roster(class_id: String) -> void:
	var q := "/api/roster"
	if class_id != "":
		q += "?classId=" + class_id
	_call("GET", q, {}, Callable(self, "_on_roster"))


func fetch_config() -> void:
	_call("GET", "/api/config", {}, Callable(self, "_on_config"))


func _call(method: String, path: String, body: Dictionary, cb: Callable) -> void:
	var url := api_base() + path
	var headers := PackedStringArray(["Content-Type: application/json"])
	if GameState.token != "":
		headers.append("X-Token: " + GameState.token)
	var raw := "" if method == "GET" else JSON.stringify(body)
	_pending.append(cb)
	var err := _http.request(url, headers, HTTPClient.METHOD_GET if method == "GET" else HTTPClient.METHOD_POST, raw)
	if err != OK:
		_pending.pop_back()
		request_failed.emit("请求失败")


func _on_http(_result: int, code: int, _headers: PackedStringArray, raw: PackedByteArray) -> void:
	var cb: Callable = _pending.pop_front() if _pending.size() else Callable()
	var text := raw.get_string_from_utf8()
	var parsed: Variant = JSON.parse_string(text)
	if code >= 400 or typeof(parsed) != TYPE_DICTIONARY:
		var msg := "请求失败"
		if typeof(parsed) == TYPE_DICTIONARY and (parsed as Dictionary).has("error"):
			msg = str((parsed as Dictionary)["error"])
		request_failed.emit(msg)
		return
	if cb.is_valid():
		cb.call(parsed)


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
