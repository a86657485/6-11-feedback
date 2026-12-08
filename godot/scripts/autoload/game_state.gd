extends Node

signal state_changed
signal hint_changed

var token: String = ""
var student_id: String = ""
var class_id: String = ""
var display_name: String = ""
var guest: bool = false
var intro_seen: bool = false
var exam_unlocked: bool = false
var exam_closed_by_teacher: bool = false
var reward_eligible: bool = false
var knowledge_passed: bool = false
var hint_remaining: int = 5
var hint_used: int = 0
var stations: Dictionary = {}
var latest: Variant = null
var last_exam_result: Dictionary = {}
var reward_progress: Dictionary = {}
var focus_target: String = "login"
var undo_stack: Array = []
var misses: Dictionary = {}
var config: Dictionary = {}

func reset_local() -> void:
	token = ""
	student_id = ""
	class_id = ""
	display_name = ""
	guest = false
	intro_seen = false
	exam_unlocked = false
	exam_closed_by_teacher = false
	reward_eligible = false
	knowledge_passed = false
	hint_remaining = 5
	hint_used = 0
	stations = {}
	latest = null
	last_exam_result = {}
	reward_progress = {}
	focus_target = "login"
	undo_stack.clear()
	misses.clear()
	state_changed.emit()

func apply_server(payload: Dictionary) -> void:
	var student: Dictionary = payload.get("student", {})
	if student:
		student_id = str(student.get("id", student_id))
		class_id = str(student.get("classId", class_id))
		display_name = str(student.get("displayName", display_name))
		guest = bool(student.get("guest", guest))
	if payload.has("token"):
		token = str(payload["token"])
	if OS.has_feature("web") and not token.is_empty():
		var js_cls := JavaScriptBridge.get_interface("G6L11Classroom")
		if js_cls != null:
			js_cls.setToken(token)
	var state: Dictionary = payload
	if payload.has("state") and typeof(payload["state"]) == TYPE_DICTIONARY:
		state = payload["state"]
	if state.has("studentId"):
		student_id = str(state.get("studentId", student_id))
		class_id = str(state.get("classId", class_id))
		display_name = str(state.get("displayName", display_name))
	intro_seen = bool(state.get("introSeen", intro_seen))
	exam_closed_by_teacher = bool(state.get("examClosedByTeacher", exam_closed_by_teacher))
	exam_unlocked = bool(state.get("examUnlocked", exam_unlocked)) and (not exam_closed_by_teacher)
	reward_eligible = bool(state.get("rewardEligible", reward_eligible))
	knowledge_passed = bool(state.get("knowledgePassed", knowledge_passed))
	hint_remaining = int(state.get("hintRemaining", hint_remaining))
	hint_used = int(state.get("hintUsed", hint_used))
	stations = state.get("stations", stations)
	latest = state.get("latest", latest)
	if payload.has("examResult") and typeof(payload["examResult"]) == TYPE_DICTIONARY:
		last_exam_result = payload["examResult"]
	reward_progress = state.get("rewardProgress", reward_progress)
	state_changed.emit()
	hint_changed.emit()

func station_passed(id: String) -> bool:
	if not stations.has(id):
		return false
	return bool(stations[id].get("passed", false))

func station_verified(id: String) -> bool:
	if not stations.has(id):
		return false
	return bool(stations[id].get("verified", false))

func push_undo(item: Dictionary) -> void:
	undo_stack.append(item)

func pop_undo(prefix: String = "") -> Dictionary:
	for index in range(undo_stack.size() - 1, -1, -1):
		var item: Dictionary = undo_stack[index]
		if str(item.get("kind", "")).begins_with(prefix):
			undo_stack.remove_at(index)
			return item
	return {}
