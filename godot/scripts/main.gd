extends Control

## 六年级第11课学生端主界面骨架。未走查、未经独立审查，不得称课堂可用。
## Win7：少粒子/少模糊；视频点播可暂停；CHAR-player 按帧裁切，不整表当场景。

const CLASSES := ["601", "602", "603", "604", "605", "606"]
const STATIONS := ["station1", "station2", "station3"]
const UI := preload("res://scripts/ui_style.gd")
const FX := preload("res://scripts/feedback_fx.gd")
const CampusWorld := preload("res://scripts/campus_world.gd")
const HUD_HEIGHT := 72
const FOOTER_HEIGHT := 44
const StoryAlarmView := preload("res://scripts/story_alarm_view.gd")
const STORY_BEATS := [
	{
		"question": "闹钟响了三遍，小智怎么还不醒？",
		"image": "res://assets/locked/I-01.png",
		"recap": "闹钟只管按时响，根本不管小智醒没醒；妈妈会先看小智反应，再决定怎么叫。"
	},
	{
		"question": "10 秒挑战：闭眼能精准停在 3.0 秒吗？",
		"image": "res://assets/locked/I-02.png",
		"recap": "看不见结果只能盲猜；眼睛看到跳动的数字（反馈），就能随时调整精准按停！"
	},
	{
		"question": "校园三大故障求助：谁来帮忙改造？",
		"image": "res://assets/learning/lunch-handoff.webp",
		"recap": "直饮台倒奶溢出、队服洗不净、饭盒没热透！变身「校园反馈改造师」，出发查明真相吧！"
	},
]
const STATION_NAMES := {
	"station1": "直饮台",
	"station2": "值日室",
	"station3": "热餐台",
}

var root: Control
var hud: HBoxContainer
var hud_back: PanelContainer
var screen_title: Label
var stage: Control
var station_scene: Control
var station_action_shelf: HBoxContainer
var station_visual_panel: PanelContainer
var station_reading: Label
var station_decision: Label
var toast: Label
var focus_ring: ColorRect
var hint_btn: Button
var undo_btn: Button
var replay_btn: Button
var station_more: MenuButton
var station_actions: Array[Callable] = []

var screen: String = "login"
var roster_cache: Dictionary = {}
var roster_class_cached: String = ""
var _login_list: ItemList
var _login_filtered: Array = []
var selected_class: String = "601"
var selected_student: String = ""
var intro_page: int = 0
var intro_alarm_rings: int = 0
var intro_mom_step: int = 0
var intro_timer_running: bool = false
var intro_timer_blind: bool = true
var intro_timer_sec: float = 0.0
var intro_blind_stop: float = -1.0
var intro_open_stop: float = -1.0
var _intro_timer_lbl: Label
var campus_arrival := ""
var learn_mask: ColorRect
var replay_mask: ColorRect
var replay_origin: Control
var video_player: VideoStreamPlayer
var video_panel: PanelContainer

# S1 local
var s1_table: Dictionary = {}
var s1_campus_id: String = ""
var s1_campus_proc: String = ""
var s1_campus_fb: String = ""
var s1_learn_done: bool = false
var s1_cup_level := 24
var s1_blind_done: bool = false
var s1_blind_revealed: bool = false
var s1_blind_level: float = 18.0
var s1_blind_holding: bool = false
var s1_cup_evidence: Dictionary = {}

# S2 local
var s2_q1 := ""
var s2_q2 := ""
var s2_q3 := ""
var s2_q4d := ""
var s2_q4i := ""
var s2_learn_done: bool = false
var s2_observe_played: bool = false
var s2_meal_clue := ""
var s2_wash_done: bool = false
var s2_oven_done: bool = false
var s2_probe_done: bool = false

# S3 local
var s3_input := ""
var s3_output := ""
var s3_detect: bool = false
var s3_edge: bool = false
var s3_compute := ""
var s3_replaced: bool = false
var s3_two: Array = []
var s3_learn_done: bool = false
var s3_sim_played: bool = false
var s3_edge_played: bool = false
var s3_setpoint: int = 60
var s3_phase := 0
var s3_old_oven_temp: int = 60
var s3_old_oven_taps: int = 0
var s3_canvas_snapshot: Dictionary = {}
var s3_lab_case := 1
var s3_lab_results: Dictionary = {}
var s3_draft_plan: Dictionary = {}
var s3_diagnostic: Dictionary = {}
var s1_step: int = 0
var s2_step: int = 0
var _idle_sec: float = 0.0
var _learn_first: bool = true

# Exam
var exam_questions: Array = []
var exam_responses: Dictionary = {}
var exam_index: int = 0
var exam_include_challenge: bool = false


func _ready() -> void:
	add_to_group("g6l11_ui")
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var th: Theme = load("res://ui/classroom_theme.tres")
	if th:
		theme = UI.classroom(th)
	_build_shell()
	GameState.state_changed.connect(_on_state)
	GameState.hint_changed.connect(_refresh_hud)
	ClassroomBridge.request_failed.connect(_on_request_failed)
	ClassroomBridge.fetch_config()
	_show_login()


func _build_shell() -> void:
	root = self
	var bg := ColorRect.new()
	bg.color = UI.SAND
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(bg)

	hud_back = PanelContainer.new()
	hud_back.add_theme_stylebox_override("panel", UI.box(UI.FOREST, UI.FOREST, 0, Vector2(24, 8)))
	hud_back.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	hud_back.offset_bottom = HUD_HEIGHT
	add_child(hud_back)
	hud = HBoxContainer.new()
	hud.add_theme_constant_override("separation", 10)
	hud_back.add_child(hud)

	var titles := VBoxContainer.new()
	titles.add_theme_constant_override("separation", 0)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud.add_child(titles)
	var title := _panel_label("通过反馈知效果", 23)
	title.add_theme_color_override("font_color", UI.WHITE)
	titles.add_child(title)
	screen_title = _panel_label("校园巡查", 14)
	screen_title.add_theme_color_override("font_color", UI.GOLD)
	titles.add_child(screen_title)

	undo_btn = Button.new()
	undo_btn.text = "撤回"
	undo_btn.pressed.connect(_undo)
	hud.add_child(undo_btn)

	hint_btn = Button.new()
	hint_btn.text = "通关法宝"
	hint_btn.pressed.connect(_use_hint)
	hud.add_child(hint_btn)

	replay_btn = Button.new()
	replay_btn.text = "剧情回放"
	replay_btn.pressed.connect(_replay_story)
	hud.add_child(replay_btn)

	station_more = MenuButton.new()
	station_more.text = "更多"
	station_more.flat = false
	station_more.get_popup().id_pressed.connect(func(index: int):
		if index >= 0 and index < station_actions.size():
			var chosen := station_actions[index]
			chosen.call()
	)
	hud.add_child(station_more)

	stage = Control.new()
	stage.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	stage.offset_top = HUD_HEIGHT
	stage.offset_bottom = -FOOTER_HEIGHT
	stage.clip_contents = true
	add_child(stage)

	var footer := ColorRect.new()
	footer.color = UI.PAPER
	footer.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	footer.offset_top = -FOOTER_HEIGHT
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(footer)

	toast = Label.new()
	toast.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	toast.offset_top = -FOOTER_HEIGHT
	toast.offset_left = 16
	toast.offset_right = -16
	toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	toast.add_theme_color_override("font_color", Color(0.15, 0.27, 0.24))
	add_child(toast)

	video_panel = PanelContainer.new()
	video_panel.visible = false
	_center_fixed(video_panel, 720, 420)
	add_child(video_panel)
	var vv := VBoxContainer.new()
	video_panel.add_child(vv)
	video_player = VideoStreamPlayer.new()
	video_player.custom_minimum_size = Vector2(700, 360)
	vv.add_child(video_player)
	var row := HBoxContainer.new()
	vv.add_child(row)
	var play_btn := Button.new()
	play_btn.text = "播放／暂停"
	play_btn.pressed.connect(_toggle_video)
	row.add_child(play_btn)
	var close_v := Button.new()
	close_v.text = "关闭"
	close_v.pressed.connect(func():
		video_player.stop()
		video_panel.visible = false
	)
	row.add_child(close_v)


func _clear_stage() -> void:
	for c in stage.get_children():
		stage.remove_child(c)
		c.queue_free()
	_set_focus(null)
	station_scene = null
	station_action_shelf = null
	station_visual_panel = null
	station_actions.clear()
	station_more.get_popup().clear()
	if toast != null:
		toast.text = ""
	_idle_sec = 0.0
	_intro_timer_lbl = null
	intro_timer_running = false
	s1_blind_holding = false
	screen_title.text = str(STATION_NAMES.get(screen, {
		"login": "六年级信息科技",
		"intro": "校园委托",
		"map": "校园巡查",
		"exam": "考核席",
	}.get(screen, "")))
	var in_station := screen in STATIONS
	undo_btn.visible = screen == "exam"
	hint_btn.visible = in_station or screen == "exam"
	replay_btn.visible = screen == "map" or screen == "intro"
	station_more.visible = in_station
	if in_station:
		_station_more_action("撤回上一步", _undo)
		_station_more_action("剧情回放", _replay_story)
		_station_more_action("重做本关", _reset_current)
		_station_more_action("返回校园", _show_map)


func _toast(msg: String) -> void:
	toast.text = msg
	_idle_sec = 0.0


func _on_request_failed(message: String) -> void:
	if screen == "station3" and s3_phase == 2 and is_instance_valid(primary_s3_verify):
		_update_s3_verify_button(primary_s3_verify)
	_toast(message)


func _process(delta: float) -> void:
	if intro_timer_running and screen == "intro" and intro_page == 1:
		intro_timer_sec = minf(9.9, intro_timer_sec + delta)
		if is_instance_valid(_intro_timer_lbl):
			if intro_timer_blind and intro_timer_sec >= 0.7:
				_intro_timer_lbl.text = "?.? 秒（已遮挡，靠感觉按停！）"
			else:
				_intro_timer_lbl.text = "%.1f 秒" % intro_timer_sec
	if s1_blind_holding and screen == "station1" and not s1_blind_done:
		s1_blind_level = minf(98.0, s1_blind_level + delta * 28.0)
	# 约20秒停顿：加强当前导航提示，不泄答案
	if screen in ["login", ""] or learn_mask != null or replay_mask != null:
		return
	_idle_sec += delta
	if _idle_sec >= 20.0:
		_idle_sec = 0.0
		_nav_nudge()


func _reset_session_local() -> void:
	intro_page = 0
	intro_alarm_rings = 0
	intro_mom_step = 0
	intro_timer_running = false
	intro_timer_sec = 0.0
	intro_blind_stop = -1.0
	intro_open_stop = -1.0
	campus_arrival = ""
	s1_table.clear()
	s1_campus_id = ""
	s1_campus_proc = ""
	s1_campus_fb = ""
	s1_learn_done = false
	s1_cup_level = 24
	s1_blind_done = false
	s1_blind_revealed = false
	s1_blind_level = 18.0
	s1_blind_holding = false
	s1_cup_evidence.clear()
	s1_step = 0
	s2_q1 = ""
	s2_q2 = ""
	s2_q3 = ""
	s2_q4d = ""
	s2_q4i = ""
	s2_learn_done = false
	s2_observe_played = false
	s2_meal_clue = ""
	s2_wash_done = false
	s2_oven_done = false
	s2_probe_done = false
	s2_step = 0
	s3_input = ""
	s3_output = ""
	s3_detect = false
	s3_edge = false
	s3_compute = ""
	s3_replaced = false
	s3_two.clear()
	s3_learn_done = false
	s3_sim_played = false
	s3_edge_played = false
	s3_setpoint = 60
	s3_phase = 0
	s3_old_oven_temp = 60
	s3_old_oven_taps = 0
	s3_canvas_snapshot.clear()
	s3_flow_passed = false
	s3_lab_results.clear()
	s3_draft_plan.clear()
	s3_diagnostic.clear()
	exam_questions.clear()
	exam_responses.clear()
	exam_index = 0
	exam_include_challenge = false


func _nav_nudge() -> void:
	match screen:
		"station1":
			_toast("选：你是怎么知道结果的。")
		"station2":
			_toast("先分清：谁在看效果。")
		"station3":
			_toast(_s3_step_tip())
		"intro":
			pass
		"exam":
			_toast("先看清题目在问什么。")
		_:
			pass



func _refresh_hud() -> void:
	hint_btn.text = "通关法宝（剩%d）" % GameState.hint_remaining
	hint_btn.disabled = GameState.hint_remaining <= 0


func _on_state() -> void:
	_refresh_hud()
	if screen == "map":
		_show_map()
	elif screen.begins_with("station") or screen == "exam" or screen == "intro":
		pass


func on_config(data: Dictionary) -> void:
	GameState.config = data


func on_roster(data: Dictionary) -> void:
	roster_cache = data
	# Remember which class this payload was for (students share classId; empty => all)
	var seen := ""
	for s in data.get("students", []):
		var cid := str(s.get("classId", ""))
		if cid != "":
			seen = cid
			break
	if seen != "":
		roster_class_cached = seen
	elif selected_class != "":
		roster_class_cached = selected_class
	# Never rebuild login (or pull user back) once left login; only refresh list widgets
	if screen != "login":
		return
	_fill_login_roster_list()


func on_exam_paper(data: Dictionary) -> void:
	exam_questions = data.get("questions", [])
	# 解锁挑战层时跳到首道挑战题，不重刷基础层
	if exam_include_challenge:
		exam_index = 0
		for i in range(exam_questions.size()):
			if str(exam_questions[i].get("tier", "")) == "challenge":
				exam_index = i
				break
	else:
		exam_index = 0
	_show_exam()


func show_hint(data: Dictionary) -> void:
	_toast(str(data.get("text", "看看下一步该点哪里。")))


func on_redeem(data: Dictionary) -> void:
	_toast(str(data.get("message", "暂不能兑换")))


func _use_hint() -> void:
	var st := screen if screen in STATIONS else ("exam" if screen == "exam" else "station1")
	var misses := int(GameState.misses.get(st, 1))
	ClassroomBridge.use_hint(st, misses)


func _undo() -> void:
	var prefix := _undo_prefix()
	if prefix.is_empty():
		return
	var item := GameState.pop_undo(prefix)
	if item.is_empty():
		_toast("没有可撤回的步骤")
		return
	match str(item.get("kind", "")):
		"s1_table":
			var row := str(item.get("row"))
			var previous := str(item.get("prev", ""))
			if previous.is_empty():
				s1_table.erase(row)
			else:
				s1_table[row] = previous
			s1_step = 0
			_show_s1()
		"s1_campus":
			set(str(item.get("field")), item.get("prev", ""))
			s1_step = 1
			_show_s1()
		"s2_q":
			var field := str(item.get("field"))
			set(field, item.get("prev", ""))
			s2_step = 2 if field in ["s2_q4d", "s2_q4i"] else 1
			_show_s2()
		"s3_field":
			set(str(item.get("field")), item.get("prev"))
			s3_phase = int(item.get("phase", s3_phase))
			s3_replaced = s3_compute == "replace_setpoint"
			s3_lab_results.clear()
			_show_s3()
		"exam":
			var qid := str(item.get("qid"))
			exam_responses.erase(qid)
			exam_index = int(item.get("prev_index", exam_index))
			_toast("已撤回本题")
			_show_exam()
		_:
			_toast("已撤回")


func _undo_prefix() -> String:
	return {"station1": "s1_", "station2": "s2_", "station3": "s3_", "exam": "exam"}.get(screen, "")


func _reset_current() -> void:
	if screen not in STATIONS:
		return
	var dlg := ConfirmationDialog.new()
	dlg.title = "重做本关"
	dlg.dialog_text = "清掉本关进度，其他站保留。不扣分。"
	dlg.ok_button_text = "重做"
	dlg.cancel_button_text = "取消"
	add_child(dlg)
	dlg.confirmed.connect(func():
		var prefix := _undo_prefix()
		GameState.undo_stack = GameState.undo_stack.filter(func(item):
			return not str(item.get("kind", "")).begins_with(prefix)
		)
		if screen == "station1":
			s1_table.clear(); s1_campus_id = ""; s1_campus_proc = ""; s1_campus_fb = ""; s1_learn_done = false; s1_step = 0
			s1_cup_level = 24
			s1_blind_done = false
			s1_blind_revealed = false
			s1_blind_level = 18.0
			s1_blind_holding = false
			s1_cup_evidence.clear()
		elif screen == "station2":
			s2_q1 = ""; s2_q2 = ""; s2_q3 = ""; s2_q4d = ""; s2_q4i = ""; s2_learn_done = false; s2_step = 0; s2_observe_played = false
			s2_meal_clue = ""
			s2_wash_done = false; s2_oven_done = false; s2_probe_done = false
		elif screen == "station3":
			s3_input = ""; s3_output = ""; s3_detect = false; s3_edge = false; s3_compute = ""; s3_replaced = false; s3_two.clear(); s3_learn_done = false
			s3_phase = 0
			s3_old_oven_temp = 60
			s3_old_oven_taps = 0
			s3_canvas_snapshot.clear()
			s3_flow_passed = false
			s3_lab_case = 1
			s3_lab_results.clear()
			s3_draft_plan.clear()
			s3_diagnostic.clear()
			s3_sim_played = false
			s3_edge_played = false
			s3_setpoint = 60
		ClassroomBridge.reset_station(screen)
		_toast("本关已清空，可重做")
		_open_station(screen)
		dlg.queue_free()
	)
	dlg.canceled.connect(func(): dlg.queue_free())
	dlg.popup_centered()


func _replay_story() -> void:
	if replay_mask != null:
		return
	replay_origin = get_viewport().gui_get_focus_owner()
	replay_mask = _make_dim_mask()
	replay_mask.color = UI.FOREST
	add_child(replay_mask)
	stage.hide()
	hud_back.hide()

	var panel := PanelContainer.new()
	_center_fixed(panel, 925, 420)
	panel.add_theme_stylebox_override("panel", UI.box(UI.PAPER, UI.GOLD, 17, Vector2(18, 12)))
	replay_mask.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)
	var top := HBoxContainer.new()
	column.add_child(top)
	var header := _panel_label("剧情回放", 23)
	header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(header)
	var close := Button.new()
	close.text = "× 关闭"
	close.pressed.connect(_close_story_replay)
	top.add_child(close)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(row)
	var illustration := _art(str(STORY_BEATS[0]["image"]))
	illustration.custom_minimum_size = Vector2(508, 300)
	row.add_child(illustration)
	var captions := VBoxContainer.new()
	captions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	captions.add_theme_constant_override("separation", 12)
	row.add_child(captions)
	var question := _panel_label("", 23)
	var recap := _panel_label("", 18)
	captions.add_child(question)
	captions.add_child(recap)
	var next := Button.new()
	next.custom_minimum_size.y = 43
	UI.emphasize(next)
	column.add_child(next)
	var scene := {"index": 0}
	var update := func():
		var beat: Dictionary = STORY_BEATS[scene["index"]]
		illustration.texture = _tex(str(beat["image"]))
		question.text = str(beat["question"])
		recap.text = str(beat["recap"])
		next.text = "下一幕" if scene["index"] + 1 < STORY_BEATS.size() else "结束回放"
	update.call()
	next.pressed.connect(func():
		scene["index"] += 1
		if scene["index"] >= STORY_BEATS.size():
			_close_story_replay()
		else:
			update.call()
	)
	close.grab_focus()


func _close_story_replay() -> void:
	if replay_mask == null:
		return
	replay_mask.hide()
	replay_mask.queue_free()
	replay_mask = null
	stage.show()
	hud_back.show()
	if is_instance_valid(replay_origin) and replay_origin.is_visible_in_tree():
		replay_origin.grab_focus()
	replay_origin = null


func _center_fixed(ctrl: Control, w: float, h: float) -> void:
	# PRESET_CENTER with size=0 puts top-left at parent center; pin anchors after known size.
	ctrl.anchor_left = 0.5
	ctrl.anchor_top = 0.5
	ctrl.anchor_right = 0.5
	ctrl.anchor_bottom = 0.5
	ctrl.offset_left = -w * 0.5
	ctrl.offset_top = -h * 0.5
	ctrl.offset_right = w * 0.5
	ctrl.offset_bottom = h * 0.5
	ctrl.custom_minimum_size = Vector2(w, h)


func _make_dim_mask() -> ColorRect:
	var mask := ColorRect.new()
	mask.name = "DimMask"
	mask.color = Color(0.05, 0.08, 0.07, 0.55)
	mask.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mask.mouse_filter = Control.MOUSE_FILTER_STOP
	return mask


func _roster_needs_fetch(class_id: String) -> bool:
	if roster_cache.is_empty():
		return true
	if roster_class_cached == "":
		return true
	return roster_class_cached != class_id


func _fill_login_roster_list() -> void:
	if _login_list == null or not is_instance_valid(_login_list):
		return
	_login_list.clear()
	_login_filtered.clear()
	selected_student = ""
	var students: Array = roster_cache.get("students", [])
	for s in students:
		if str(s.get("classId")) == selected_class:
			_login_filtered.append(s)
			_login_list.add_item(str(s.get("name")))


func _show_login() -> void:
	screen = "login"
	_clear_stage()
	var art := _art("res://assets/locked/MB-01.png")
	art.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	stage.add_child(art)
	var login_card := PanelContainer.new()
	login_card.add_theme_stylebox_override("panel", UI.box(UI.PAPER, UI.LINE, 18, Vector2(26, 18)))
	login_card.set_anchors_and_offsets_preset(PRESET_CENTER_RIGHT)
	login_card.offset_left = -592
	login_card.offset_right = -30
	login_card.offset_top = -238
	login_card.offset_bottom = 238
	stage.add_child(login_card)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	login_card.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 10)
	scroll.add_child(box)
	box.add_child(_panel_label("接下校园巡查", 33))
	box.add_child(_panel_label("选班级，再选姓名。", 17))
	var class_row := HBoxContainer.new()
	class_row.add_theme_constant_override("separation", 6)
	box.add_child(class_row)
	var group := ButtonGroup.new()
	for cid in CLASSES:
		var b := Button.new()
		b.text = cid
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = (cid == selected_class)
		b.custom_minimum_size = Vector2(64, 36)
		b.pressed.connect(func(c=cid):
			if selected_class == c and not _roster_needs_fetch(c):
				return
			selected_class = c
			selected_student = ""
			if _roster_needs_fetch(c):
				ClassroomBridge.fetch_roster(c)
			else:
				_fill_login_roster_list()
		)
		class_row.add_child(b)
	# 仅当缓存空或不是当前班时才拉名单；勿用 testMode 当重拉条件（会与 on_roster→重建形成死循环）
	if _roster_needs_fetch(selected_class):
		ClassroomBridge.fetch_roster(selected_class)
	var list := ItemList.new()
	list.custom_minimum_size.y = 176
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(list)
	_login_list = list
	list.item_selected.connect(func(i):
		if i >= 0 and i < _login_filtered.size():
			selected_student = str(_login_filtered[i].get("id"))
	)
	_fill_login_roster_list()
	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 10)
	box.add_child(btn_row)
	var go := Button.new()
	go.text = "进入课堂"
	go.custom_minimum_size = Vector2(160, 40)
	go.pressed.connect(func():
		if selected_student == "":
			_toast("请先选姓名")
			return
		go.disabled = true
		ClassroomBridge.login(selected_class, selected_student)
		var ok: bool = await ClassroomBridge.state_sync_finished
		if is_instance_valid(go):
			go.disabled = false
		if not ok or screen != "login":
			return
		_reset_session_local()
		if GameState.intro_seen:
			_show_map()
		else:
			_show_intro()
	)
	btn_row.add_child(go)
	UI.emphasize(go)
	# 正式课堂不开放名单外入口；仅测试模式保留，避免学生绕过名单
	if bool(GameState.config.get("testMode", false)):
		var guest := Button.new()
		guest.text = "名单外姓名（测试）"
		guest.custom_minimum_size = Vector2(200, 40)
		guest.pressed.connect(func():
			guest.disabled = true
			ClassroomBridge.login(selected_class, "", "测试生", true)
			var ok: bool = await ClassroomBridge.state_sync_finished
			if is_instance_valid(guest):
				guest.disabled = false
			if not ok or screen != "login":
				return
			_reset_session_local()
			_show_intro()
		)
		btn_row.add_child(guest)
	if bool(GameState.config.get("testMode", false)):
		box.add_child(_panel_label("本机测试 · 虚构名册", 14))
	_set_focus(go)


func _show_intro() -> void:
	screen = "intro"
	_clear_stage()
	if intro_page >= STORY_BEATS.size():
		ClassroomBridge.mark_intro()
		_show_map()
		return
	var page: Dictionary = STORY_BEATS[intro_page]
	var art := _art(str(page["image"]))
	art.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	stage.add_child(art)
	var box_panel := PanelContainer.new()
	box_panel.add_theme_stylebox_override("panel", UI.box(UI.PAPER, UI.LINE, 16, Vector2(22, 16)))
	box_panel.set_anchors_and_offsets_preset(PRESET_LEFT_WIDE)
	box_panel.offset_left = 24
	box_panel.offset_right = 512
	box_panel.offset_top = 18
	box_panel.offset_bottom = -18
	stage.add_child(box_panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box_panel.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 10)
	scroll.add_child(box)
	var step_tag := _panel_label("趣味导入 · 第 %d / 3 幕" % [intro_page + 1], 14)
	step_tag.add_theme_color_override("font_color", UI.TEAL)
	box.add_child(step_tag)
	box.add_child(_panel_label(str(page["question"]), 26))
	var next := Button.new()
	var focus: Control = next
	if intro_page == 0:
		var clock := StoryAlarmView.new()
		box.add_child(clock)
		var status_card := PanelContainer.new()
		status_card.add_theme_stylebox_override("panel", UI.box(UI.SAND, UI.LINE, 10, Vector2(14, 10)))
		box.add_child(status_card)
		var bubble := _panel_label("", 17)
		status_card.add_child(bubble)
		var row_a := HBoxContainer.new()
		row_a.add_theme_constant_override("separation", 8)
		box.add_child(row_a)
		var ring := Button.new()
		ring.text = "按响普通闹钟"
		ring.custom_minimum_size = Vector2(150, 42)
		var mom_btn := Button.new()
		mom_btn.custom_minimum_size = Vector2(210, 42)
		var refresh_p0 := func():
			if intro_mom_step == 0:
				bubble.text = "小智反应：蒙被呼呼大睡（闹钟已响 %d 次，他还是没醒！）" % intro_alarm_rings if intro_alarm_rings > 0 else "先点「按响普通闹钟」，看看小智醒不醒！"
				mom_btn.text = "换妈妈来：先喊小智一声"
				mom_btn.visible = intro_alarm_rings > 0
				next.disabled = true
			elif intro_mom_step == 1:
				bubble.text = "小智反应：翻了个身继续睡！你看到了这个反应，该怎么办？"
				mom_btn.text = "看他没醒：再叫并拍拍肩膀"
				mom_btn.visible = true
				next.disabled = true
			else:
				bubble.text = "✓ 小智揉眼起床啦！闹钟只管响（无反馈），妈妈看反应调办法（有反馈）！"
				status_card.add_theme_stylebox_override("panel", UI.box(Color("e3f3eb"), UI.TEAL, 10, Vector2(14, 10)))
				mom_btn.visible = false
				next.disabled = false
		ring.pressed.connect(func():
			intro_alarm_rings += 1
			clock.ring()
			FX.shake(status_card, 6.0)
			refresh_p0.call()
		)
		mom_btn.pressed.connect(func():
			intro_mom_step += 1
			FX.play_chime_ok(self)
			refresh_p0.call()
			if intro_mom_step >= 2:
				_set_focus(next)
		)
		row_a.add_child(ring)
		row_a.add_child(mom_btn)
		UI.emphasize(mom_btn)
		refresh_p0.call()
		var vid_h := Button.new()
		vid_h.text = "看动画：闹钟 vs 妈妈叫醒"
		vid_h.pressed.connect(func(): _play_video_key("H"))
		box.add_child(vid_h)
		focus = ring if intro_alarm_rings == 0 else (mom_btn if intro_mom_step < 2 else next)
	elif intro_page == 1:
		box.add_child(_panel_label("来玩 10 秒小挑战！先把秒表精准停在 3.0 秒。", 17))
		var timer_card := PanelContainer.new()
		timer_card.add_theme_stylebox_override("panel", UI.box(UI.FOREST, UI.GOLD, 12, Vector2(16, 14)))
		box.add_child(timer_card)
		var tc := VBoxContainer.new()
		tc.add_theme_constant_override("separation", 6)
		timer_card.add_child(tc)
		_intro_timer_lbl = _panel_label("准备就绪 · 目标 3.0 秒", 24)
		_intro_timer_lbl.add_theme_color_override("font_color", UI.GOLD)
		tc.add_child(_intro_timer_lbl)
		var res_lbl := _panel_label("先试【蒙眼计时】：0.7 秒后数字会被遮住，看你能不能靠猜停准！", 15)
		res_lbl.add_theme_color_override("font_color", UI.WHITE)
		tc.add_child(res_lbl)
		var row_t := HBoxContainer.new()
		row_t.add_theme_constant_override("separation", 8)
		box.add_child(row_t)
		var b_start := Button.new()
		b_start.custom_minimum_size = Vector2(180, 44)
		var b_stop := Button.new()
		b_stop.text = "停在 3.0 秒！"
		b_stop.custom_minimum_size = Vector2(160, 44)
		b_stop.disabled = true
		var update_p1 := func():
			if intro_blind_stop < 0.0:
				b_start.text = "① 开始蒙眼计时"
				next.disabled = false
			elif intro_open_stop < 0.0:
				b_start.text = "② 看着数字再试"
				res_lbl.text = "蒙眼停在 %.1f 秒（偏了 %.1f 秒）！现在看着数字再试一次！" % [intro_blind_stop, absf(intro_blind_stop - 3.0)]
				next.disabled = false
			else:
				b_start.text = "再玩一次看着数字"
				res_lbl.text = "对比：蒙眼 %.1f 秒 vs 看着数字 %.1f 秒！能看到结果随时调整，这就是反馈！" % [intro_blind_stop, intro_open_stop]
				next.disabled = false
		b_start.pressed.connect(func():
			intro_timer_blind = intro_blind_stop < 0.0
			intro_timer_sec = 0.0
			intro_timer_running = true
			b_start.disabled = true
			b_stop.disabled = false
			UI.emphasize(b_stop)
			_set_focus(b_stop)
		)
		b_stop.pressed.connect(func():
			if not intro_timer_running:
				return
			intro_timer_running = false
			b_stop.disabled = true
			b_start.disabled = false
			if intro_timer_blind:
				intro_blind_stop = intro_timer_sec
				_intro_timer_lbl.text = "揭晓：%.1f 秒！" % intro_blind_stop
				FX.shake(timer_card, 8.0)
			else:
				intro_open_stop = intro_timer_sec
				_intro_timer_lbl.text = "看着数字结果：%.1f 秒！" % intro_open_stop
				FX.play_chime_ok(self)
			update_p1.call()
		)
		row_t.add_child(b_start)
		row_t.add_child(b_stop)
		UI.emphasize(b_start)
		update_p1.call()
		focus = b_start
	else:
		box.add_child(_panel_label(str(page["recap"]), 18))
		var clues := PanelContainer.new()
		clues.add_theme_stylebox_override("panel", UI.box(UI.SAND, UI.LINE, 10, Vector2(14, 10)))
		box.add_child(clues)
		clues.add_child(_panel_label("今日三大改造委托：\n1. 直饮台：体验盲倒与看液面，找出日常反馈\n2. 值日室：分清人看效果与机器自检，装传感器\n3. 热餐台：动手画出含反馈流程图并闭环试跑", 16))
		var video := Button.new()
		video.text = "看校园三大故障短片"
		video.custom_minimum_size.y = 42
		video.pressed.connect(func(): _play_video_key("I"))
		box.add_child(video)
		focus = next
	next.text = ["下一幕：玩 10 秒反馈挑战 →", "下一幕：接下校园求助令 →", "接下委托，进入校园！"][intro_page]
	next.custom_minimum_size.y = 44
	UI.emphasize(next)
	next.pressed.connect(func():
		intro_timer_running = false
		intro_page += 1
		_show_intro()
	)
	box.add_child(next)
	_set_focus(focus)
	var skip := Button.new()
	skip.text = "跳过导入"
	skip.pressed.connect(func():
		intro_timer_running = false
		intro_page = STORY_BEATS.size()
		_show_intro()
	)
	box.add_child(skip)


func _show_map() -> void:
	screen = "map"
	_clear_stage()
	var can_play_boat := _has_submitted_exam()
	var station_anchors := [Vector2(0.17, 0.79), Vector2(0.61, 0.76), Vector2(0.89, 0.75)]
	var entries: Array = []
	var next_id := ""
	var verified := 0
	for i in STATIONS.size():
		var id: String = STATIONS[i]
		var done := GameState.station_verified(id)
		var unlocked := i == 0 or GameState.station_verified(STATIONS[i - 1])
		var pending := GameState.station_passed(id) and not done
		var status := "已核验" if done else ("待核验" if pending else ("可前往" if unlocked else "待解锁"))
		entries.append({"id": id, "title": STATION_NAMES[id], "status": status, "unlocked": unlocked, "anchor": station_anchors[i]})
		if done:
			verified += 1
		elif next_id.is_empty() and unlocked:
			next_id = id
	var exam_status := "暂停开放" if GameState.exam_closed_by_teacher else ("可前往" if GameState.exam_unlocked else "待解锁")
	entries.append({
		"id": "exam", "title": "考核席", "status": exam_status,
		"unlocked": GameState.exam_unlocked and not GameState.exam_closed_by_teacher, "anchor": Vector2(0.72, 0.91),
	})
	if GameState.exam_unlocked and not GameState.exam_closed_by_teacher and next_id.is_empty() and not can_play_boat:
		next_id = "exam"
	var world := CampusWorld.new()
	world.configure(entries, next_id, campus_arrival)
	world.interact_requested.connect(_visit_location)
	stage.add_child(world)

	var quest := PanelContainer.new()
	quest.add_theme_stylebox_override("panel", UI.box(UI.FOREST, Color("517668"), 13, Vector2(18, 10)))
	quest.offset_left = 22
	quest.offset_top = 16
	quest.offset_right = 510
	stage.add_child(quest)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	quest.add_child(column)
	var title := _panel_label("已核验 %d／3 站" % verified, 15)
	title.add_theme_color_override("font_color", UI.GOLD)
	column.add_child(title)
	var task := _panel_label(_map_branch_tip(), 20)
	task.add_theme_color_override("font_color", UI.WHITE)
	column.add_child(task)
	var controls := _panel_label("点站点名字，走过去就会开始对话；点地面可自由走动。", 14)
	controls.add_theme_color_override("font_color", Color("d7e2ce"))
	column.add_child(controls)

	var travel := HBoxContainer.new()
	travel.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	travel.offset_left = -237
	travel.offset_right = -22
	travel.offset_top = 16
	stage.add_child(travel)
	var action := Button.new()
	travel.add_child(action)
	if can_play_boat:
		action.text = "试玩《纸船抢灯》"
		action.pressed.connect(_open_boat_preview)
		UI.emphasize(action)
		_set_focus(action)
	else:
		action.text = "前往下一处"
		action.disabled = next_id.is_empty()
		action.pressed.connect(func(): world.travel_to(next_id))


func _has_submitted_exam() -> bool:
	return GameState.reward_eligible or GameState.knowledge_passed


func _open_boat_preview() -> void:
	if not _has_submitted_exam():
		_toast("基础层达标（≥13/16 且各部分过半）即可解锁《纸船抢灯》！")
		return
	if OS.has_feature("web"):
		var classroom := JavaScriptBridge.get_interface("G6L11Classroom")
		if classroom != null:
			if not GameState.token.is_empty():
				classroom.setToken(GameState.token)
			if classroom.openBoatPreview():
				return
	_toast("小游戏暂时没打开，请稍后再试。")


func _visit_location(id: String) -> void:
	campus_arrival = id
	if id == "exam":
		if GameState.exam_closed_by_teacher:
			_toast("老师已暂时关闭本班考核，请等待老师重新开放。")
			return
		if not GameState.exam_unlocked:
			_toast("三处核验后，考核席才会开放。")
			return
		exam_include_challenge = false
		ClassroomBridge.exam_paper(false)
		return
	var i := STATIONS.find(id)
	if i < 0:
		return
	if i > 0 and not GameState.station_verified(STATIONS[i - 1]):
		_toast("先完成%s的核验。" % STATION_NAMES[STATIONS[i - 1]])
		return
	if GameState.station_passed(id) and not GameState.station_verified(id):
		_toast("这一站已做完，去提交核验。")
	else:
		_toast("")
	_open_station(id)


func _map_branch_tip() -> String:
	if _has_submitted_exam():
		return "考核已达标！点右上角去挑战《纸船抢灯》！"
	if GameState.latest is Dictionary and not GameState.latest.is_empty():
		return "考核还差一点达标，去考核席再试一次吧！"
	for id in STATIONS:
		if GameState.station_passed(id) and not GameState.station_verified(id):
			return "%s还差提交核验。" % STATION_NAMES[id]
	if not GameState.station_verified("station1"):
		return "到直饮台找陈老师，找出日常事件里的反馈。"
	if not GameState.station_verified("station2"):
		return "到值日室找小安，分清人看效果还是机器自检。"
	if not GameState.station_verified("station3"):
		return "去热餐台，动手给微波炉画出反馈流程图。"
	if GameState.exam_closed_by_teacher:
		return "三站已完成！老师暂未开放考核，请稍候。"
	return "三站全部通关！去考核席试试独立挑战吧！"


func _open_station(id: String) -> void:
	screen = id
	match id:
		"station1":
			_show_s1()
		"station2":
			_show_s2()
		"station3":
			_show_s3()


func _panel_label(copy: String, font_size: int = 18) -> Label:
	var label := Label.new()
	label.text = copy
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	return label


func _art(path: String, region: Rect2 = Rect2()) -> TextureRect:
	var art := TextureRect.new()
	var image := _tex(path)
	if image and region.has_area():
		var atlas := AtlasTexture.new()
		atlas.atlas = image
		atlas.region = region
		image = atlas
	art.texture = image
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return art


func _station_art(id: String) -> TextureRect:
	match id:
		"station1":
			return _art("res://assets/learning/bg-s1-drinkbar.webp")
		"station2":
			return _art("res://assets/placeholders/S2-01.png")
		_:
			return _art("res://assets/learning/heat-workbench.webp")


func _station_page(id: String, steps: Array, active: int) -> VBoxContainer:
	screen = id
	_clear_stage()
	var wall := _station_art(id)
	wall.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	wall.modulate = Color("626e5a")
	stage.add_child(wall)
	var layout := HBoxContainer.new()
	layout.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	layout.offset_left = 24
	layout.offset_right = -24
	layout.offset_top = 16
	layout.offset_bottom = -16
	layout.add_theme_constant_override("separation", 16)
	stage.add_child(layout)
	var field := VBoxContainer.new()
	field.custom_minimum_size.x = 378
	field.add_theme_constant_override("separation", 9)
	layout.add_child(field)
	station_scene = Control.new()
	station_scene.custom_minimum_size.y = 292
	station_scene.clip_contents = true
	field.add_child(station_scene)
	var scene := _station_art(id)
	scene.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	station_scene.add_child(scene)
	if id == "station1":
		var chen_tex := _tex("res://assets/placeholders/CHAR-drink-front.png")
		if chen_tex:
			var chen := TextureRect.new()
			chen.name = "ChenPortrait"
			chen.texture = chen_tex
			chen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			chen.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			chen.mouse_filter = Control.MOUSE_FILTER_IGNORE
			chen.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT)
			chen.offset_left = -126
			chen.offset_right = -14
			chen.offset_top = -268
			chen.offset_bottom = -8
			station_scene.add_child(chen)

	var brief := PanelContainer.new()
	brief.add_theme_stylebox_override("panel", UI.box(UI.FOREST, Color("5b7b6a"), 12, Vector2(16, 12)))
	field.add_child(brief)
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 6)
	brief.add_child(words)
	var speaker := "陈老师" if id == "station1" else ("小安" if id == "station2" else "校园实验室")
	var name_tag := _panel_label("%s  ·  %s" % [STATION_NAMES[id], speaker], 20)
	name_tag.add_theme_color_override("font_color", UI.GOLD)
	words.add_child(name_tag)
	var dialogue: Dictionary = GameState.config.get("stations", {}).get("threeQuestions", {}).get(id, {})
	var brief_keys := ["what", "who", "check"] if active == 0 else ["check"]
	for key in brief_keys:
		var line := _panel_label(str(dialogue.get(key, "")), 16)
		line.add_theme_color_override("font_color", UI.WHITE)
		words.add_child(line)

	var work := PanelContainer.new()
	work.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	work.add_theme_stylebox_override("panel", UI.box(UI.PAPER, UI.LINE, 14, Vector2(20, 12)))
	layout.add_child(work)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	work.add_child(column)
	var progress := HBoxContainer.new()
	column.add_child(progress)
	var current_step := _panel_label(str(steps[active]), 15)
	current_step.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	current_step.add_theme_color_override("font_color", UI.TEAL)
	progress.add_child(current_step)
	var count := _panel_label("%d / %d" % [active + 1, steps.size()], 15)
	count.autowrap_mode = TextServer.AUTOWRAP_OFF
	count.add_theme_color_override("font_color", UI.MUTED)
	progress.add_child(count)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 9)
	scroll.add_child(content)
	station_action_shelf = HBoxContainer.new()
	column.add_child(station_action_shelf)
	return content


func _station_primary(_box: VBoxContainer, copy: String, action: Callable, enabled: bool = true) -> Button:
	var primary := Button.new()
	primary.text = copy
	primary.disabled = not enabled
	primary.custom_minimum_size.y = 46
	primary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	primary.pressed.connect(action)
	UI.emphasize(primary)
	station_action_shelf.add_child(primary)
	if enabled:
		_set_focus(primary)
	return primary


func _station_more_action(copy: String, action: Callable) -> void:
	station_more.get_popup().add_item(copy, station_actions.size())
	station_actions.append(action)


func _station_visual(reading: String, decision: String, heated: bool = false) -> void:
	if station_visual_panel == null:
		station_visual_panel = PanelContainer.new()
		station_visual_panel.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
		station_visual_panel.offset_left = 10
		station_visual_panel.offset_right = -10
		station_visual_panel.offset_top = -62
		station_visual_panel.offset_bottom = -10
		station_visual_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		station_scene.add_child(station_visual_panel)
		var indicators := HBoxContainer.new()
		indicators.add_theme_constant_override("separation", 10)
		station_visual_panel.add_child(indicators)
		station_reading = _panel_label("", 19)
		station_reading.autowrap_mode = TextServer.AUTOWRAP_OFF
		station_reading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		indicators.add_child(station_reading)
		station_decision = _panel_label("", 15)
		station_decision.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		station_decision.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		station_decision.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		indicators.add_child(station_decision)
	station_visual_panel.visible = not reading.is_empty() or not decision.is_empty()
	station_visual_panel.add_theme_stylebox_override("panel", UI.box(
		Color("62361f") if heated else UI.FOREST,
		Color("f3b25e") if heated else Color("77a991"), 9, Vector2(12, 6)
	))
	station_reading.visible = not reading.is_empty()
	station_reading.text = reading
	station_reading.add_theme_color_override("font_color", UI.GOLD)
	station_decision.text = decision
	station_decision.add_theme_color_override("font_color", UI.WHITE)


func _station_hotspot(copy: String, anchor: Vector2, action: Callable) -> Button:
	var hotspot := Button.new()
	hotspot.text = copy
	hotspot.add_theme_font_size_override("font_size", 15)
	hotspot.anchor_left = anchor.x
	hotspot.anchor_right = anchor.x
	hotspot.anchor_top = anchor.y
	hotspot.anchor_bottom = anchor.y
	hotspot.pressed.connect(action)
	station_scene.add_child(hotspot)
	return hotspot


func _station_learn(id: String, on_done: Callable) -> void:
	var box := _station_page(id, ["接下委托", "动手取证"], 0)
	var activities := {
		"station1": ["谁在看结果？", "陈老师把记录板交给你。先回忆人怎么发现结果有偏差。"],
		"station2": ["机器响了，就知道做得好吗？", "到屋里看看两台设备。小安想知道问题最先被谁发现。"],
		"station3": ["热餐台怎么知道该停？", "小安给你一张微波炉原图。先找出哪条信息还送不回去。"],
	}
	box.add_child(_panel_label(activities[id][0], 31))
	box.add_child(_panel_label(activities[id][1], 20))
	_station_primary(box, "打开先学卡", func(): _show_learn(id, on_done))


func _station_review(_box: VBoxContainer, id: String) -> void:
	_station_more_action("回看先学卡", func(): _show_learn(id, func(): pass))


func _show_learn(station: String, on_done: Callable) -> void:
	var cfg: Dictionary = GameState.config.get("stations", {}).get("firstLearn", {}).get(station, {})
	var already := false
	match station:
		"station1":
			already = s1_learn_done
		"station2":
			already = s2_learn_done
		"station3":
			already = s3_learn_done
	_learn_first = not already
	learn_mask = _make_dim_mask()
	learn_mask.color = UI.FOREST
	add_child(learn_mask)
	stage.hide()
	hud_back.hide()
	var panel := PanelContainer.new()
	panel.name = "LearnCard"
	panel.add_theme_stylebox_override("panel", UI.box(UI.PAPER, UI.GOLD, 17, Vector2(22, 14)))
	_center_fixed(panel, 1100, 616)
	learn_mask.add_child(panel)
	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 10)
	panel.add_child(root_v)
	var top := HBoxContainer.new()
	root_v.add_child(top)
	var title := _panel_label(str(cfg.get("title", "先看看资料")), 25)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	if already:
		var close := Button.new()
		close.text = "× 关闭"
		close.pressed.connect(_close_learn)
		top.add_child(close)
	var mid := HBoxContainer.new()
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 18)
	root_v.add_child(mid)
	var asset := str(cfg.get("asset", ""))
	if asset != "":
		var frame := PanelContainer.new()
		frame.add_theme_stylebox_override("panel", UI.box(Color.WHITE, UI.LINE, 10, Vector2(10, 10)))
		frame.custom_minimum_size = Vector2(640, 450)
		mid.add_child(frame)
		var tr := _art("res://assets/" + asset)
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tr.size_flags_vertical = Control.SIZE_EXPAND_FILL
		frame.add_child(tr)
	var notes := VBoxContainer.new()
	notes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	notes.add_theme_constant_override("separation", 14)
	mid.add_child(notes)
	for line in cfg.get("lines", []):
		var note_box := PanelContainer.new()
		note_box.add_theme_stylebox_override("panel", UI.box(UI.SAND, UI.LINE, 10))
		notes.add_child(note_box)
		note_box.add_child(_panel_label(str(line), 20))
	var start := Button.new()
	start.text = "返回探究" if already else "开始探究"
	start.custom_minimum_size.y = 44
	root_v.add_child(start)
	start.pressed.connect(func():
		_close_learn()
		on_done.call()
	)
	UI.emphasize(start)
	_add_focus_marker(start)


func _close_learn() -> void:
	learn_mask.hide()
	learn_mask.queue_free()
	learn_mask = null
	stage.show()
	hud_back.show()


# ---------- S1 ----------
func _show_s1() -> void:
	screen = "station1"
	if not s1_learn_done:
		_station_learn("station1", func():
			s1_learn_done = true
			_show_s1()
		)
		return
	var steps := ["接下委托", "观察液面", "填写反馈表", "校园迁移"]
	if not s1_cup_evidence.has("feedback"):
		var model := _station_page("station1", steps, 1)
		_station_review(model, "station1")
		_station_more_action("看倒奶反馈短片", func(): _play_video_key("S1"))
		_show_s1_cup(model)
		return
	var box := _station_page("station1", steps, s1_step + 2)
	_station_review(box, "station1")
	_station_more_action("看倒奶反馈短片", func(): _play_video_key("S1"))
	var cfg: Dictionary = GameState.config.get("stations", {}).get("s1", {})
	if s1_step == 0:
		_show_s1_table(box, cfg)
	else:
		_show_s1_transfer(box, cfg)


func _show_s1_cup(box: VBoxContainer) -> void:
	if not s1_blind_done:
		box.add_child(_panel_label("第一回挑战：按住盲倒（无反馈）", 24))
		if not s1_blind_revealed:
			box.add_child(_panel_label("杯子被纸套完全挡住了！按住下方按钮不放来倒奶，靠感觉松手，看看能不能刚好停在 60 格！", 17))
			var cover := PanelContainer.new()
			cover.custom_minimum_size = Vector2(320, 158)
			cover.add_theme_stylebox_override("panel", UI.box(UI.FOREST, UI.GOLD, 12, Vector2(18, 16)))
			box.add_child(cover)
			var cv := VBoxContainer.new()
			cv.alignment = BoxContainer.ALIGNMENT_CENTER
			cv.add_theme_constant_override("separation", 8)
			cover.add_child(cv)
			var q_mark := _panel_label("？ 遮挡罩已盖上（看不见液面）", 21)
			q_mark.add_theme_color_override("font_color", UI.GOLD)
			cv.add_child(q_mark)
			var state_tip := _panel_label("步骤① 按住左侧按钮倒牛奶 → 松手 → 步骤② 点右侧揭晓！", 15)
			state_tip.add_theme_color_override("font_color", UI.WHITE)
			cv.add_child(state_tip)
			_station_visual("？ 格", "盲倒（无视觉反馈）")
			var btn_row := HBoxContainer.new()
			btn_row.add_theme_constant_override("separation", 12)
			box.add_child(btn_row)
			var b_pour := Button.new()
			b_pour.text = "① 按住不放：盲倒牛奶"
			b_pour.custom_minimum_size = Vector2(220, 48)
			UI.emphasize(b_pour)
			var b_reveal := Button.new()
			b_reveal.text = "② 掀开遮挡看真实液面"
			b_reveal.custom_minimum_size = Vector2(220, 48)
			b_reveal.disabled = s1_blind_level <= 19.0
			b_pour.button_down.connect(func():
				s1_blind_holding = true
				state_tip.text = "正在持续往里倒……你看不见液面，随时松手！"
				_toast("正在盲倒牛奶，靠感觉判断什么时候松手……")
			)
			b_pour.button_up.connect(func():
				s1_blind_holding = false
				if s1_blind_level > 19.0:
					b_reveal.disabled = false
					UI.emphasize(b_reveal)
					state_tip.text = "已松手停下！现在点右边按钮掀开遮挡看真实液面！"
			)
			b_reveal.pressed.connect(func():
				s1_blind_holding = false
				var guess_lvl := roundi(s1_blind_level)
				if guess_lvl <= 19:
					FX.guide_error(root, cover, "还没开始倒牛奶哦", "杯子里几乎还是空的。", "请先按住左侧「按住不放：盲倒牛奶」1~2 秒再松手！")
					return
				s1_blind_revealed = true
				s1_cup_evidence["blindLevel"] = guess_lvl
				if abs(guess_lvl - 60) > 5:
					FX.play_error_tone(self)
				else:
					FX.play_chime_ok(self)
				_show_s1()
			)
			btn_row.add_child(b_pour)
			btn_row.add_child(b_reveal)
			return
		var guess_lvl := roundi(s1_blind_level)
		var diff := guess_lvl - 60
		var verdict := "只倒了 %d 格，离 60 格还差 %d 格！" % [guess_lvl, abs(diff)] if diff < -5 else (
			"倒到了 %d 格，超过 60 格满出来 %d 格啦！" % [guess_lvl, diff] if diff > 5 else
			"竟然猜中了 %d 格！但看不见液面，靠猜不一定每次都准。" % guess_lvl
		)
		var reveal_row := HBoxContainer.new()
		reveal_row.add_theme_constant_override("separation", 16)
		box.add_child(reveal_row)
		var blind_glass := preload("res://scripts/milk_cup_view.gd").new()
		blind_glass.configure(guess_lvl, 60)
		reveal_row.add_child(blind_glass)
		var r_col := VBoxContainer.new()
		r_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r_col.add_theme_constant_override("separation", 8)
		reveal_row.add_child(r_col)
		var res_panel := PanelContainer.new()
		res_panel.add_theme_stylebox_override("panel", UI.box(UI.WARN_BG if abs(diff) > 5 else Color("e3f3eb"), UI.WARN if abs(diff) > 5 else UI.TEAL, 10, Vector2(14, 10)))
		r_col.add_child(res_panel)
		res_panel.add_child(_panel_label("掀开结果：" + verdict, 18))
		r_col.add_child(_panel_label("思考：没有视觉反馈，不知道现在倒了多少，就不易控制效果！", 16))
		_station_visual("%d 格" % guess_lvl, "盲倒结果（目标 60 格）", abs(diff) > 5)
		_station_primary(box, "开始第二回：看着液面精准倒 →", func():
			s1_blind_done = true
			_show_s1()
		)
		return
	var head_row := HBoxContainer.new()
	head_row.add_theme_constant_override("separation", 10)
	box.add_child(head_row)
	var head_lbl := _panel_label("第二回：看着液面按住倒（有反馈）", 23)
	head_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head_row.add_child(head_lbl)
	var s1_vid_btn := Button.new()
	s1_vid_btn.text = "看倒奶反馈短片"
	s1_vid_btn.custom_minimum_size = Vector2(152, 34)
	s1_vid_btn.pressed.connect(func(): _play_video_key("S1"))
	head_row.add_child(s1_vid_btn)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	box.add_child(row)
	var glass := preload("res://scripts/milk_cup_view.gd").new()
	glass.configure(s1_cup_level, 60)
	row.add_child(glass)
	var readings := VBoxContainer.new()
	readings.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(readings)
	readings.add_child(_panel_label("目标：按住倒奶，盯紧 60 格标线，在 55~65 格之间松手！", 17))
	var observed := _panel_label("此刻液面 %d 格" % s1_cup_level, 22)
	readings.add_child(observed)
	_station_visual("%d 格" % s1_cup_level, "标线 60 格", s1_cup_level > 65)
	var scene_reading := station_reading
	glass.reading_changed.connect(func(level: int):
		observed.text = "此刻液面 %d 格" % level
		if is_instance_valid(scene_reading):
			scene_reading.text = "%d 格" % level
	)
	glass.pour_finished.connect(func(level: int):
		if screen != "station1" or not glass.is_inside_tree():
			return
		s1_cup_level = level
		if not s1_cup_evidence.has("levels"):
			s1_cup_evidence["levels"] = [24]
		s1_cup_evidence["levels"].append(level)
		if level > 65:
			FX.play_error_tone(self)
			_show_s1()
			FX.guide_error(root, null, "倒超标线满出来啦！", "你松手晚了一点，液面升到了 %d 格（超过 65 格）。" % level, "点「倒掉重来」，下次看到液面靠近 60 格虚线时提前松手！")
			return
		elif level >= 55:
			FX.play_chime_ok(self)
			_toast("太准了！精准停在 %d 格！快回答下方问题。" % level)
		else:
			_toast("现在停在 %d 格，还差一点，继续按住补倒即可。" % level)
		_show_s1()
	)
	if s1_cup_level > 65:
		readings.add_child(_panel_label("超过 65 格啦！点下方倒掉重来再试一次。", 16))
		_station_primary(box, "倒掉重来（回到 24 格）", func():
			s1_cup_level = 24
			_show_s1()
		)
	elif s1_cup_level < 55:
		readings.add_child(_panel_label("按住不放持续倒奶，看着液面快到 60 格就松手！", 16))
		var hold_btn := Button.new()
		hold_btn.text = "按住不放：看液面倒牛奶"
		hold_btn.custom_minimum_size.y = 48
		UI.emphasize(hold_btn)
		hold_btn.button_down.connect(func(): glass.set_holding_pour(true))
		hold_btn.button_up.connect(func(): glass.set_holding_pour(false))
		box.add_child(hold_btn)
	else:
		readings.add_child(_panel_label("停在 %d 格！靠哪条信息，你知道刚才该松手？" % s1_cup_level, 18))
		var on_act := func():
			FX.guide_error(root, readings, "把「过程」和「反馈」分清楚哦", "「我刚才按过倒牛奶」只是你做过的动作，盲倒时你也按了按钮，但不知道什么时候停。", "想一想：看着倒奶时，你的眼睛看到了什么变化才决定松手？")
		var on_obs := func():
			FX.play_chime_ok(self)
			s1_cup_evidence["feedback"] = "observed_level"
			_toast("说得太对了！把看到的反馈记进记录板。")
			_show_s1()
		for item in _shuffle_choices([
			{"key": "act", "text": "我刚才按过倒牛奶", "fn": on_act},
			{"key": "obs", "text": "我看到液面到了标线", "fn": on_obs},
		], "s1_cup_fb"):
			_s1_cup_option(box, str(item["text"]), item["fn"])


func _s1_cup_option(box: VBoxContainer, copy: String, action: Callable) -> Button:
	var option := Button.new()
	option.text = copy
	option.custom_minimum_size.y = 42
	option.pressed.connect(action)
	box.add_child(option)
	return option


func _s1_note_cup_decision(decision: String) -> void:
	if not s1_cup_evidence.has("firstDecision"):
		s1_cup_evidence["firstDecision"] = decision


func _s1_pour(glass, controls: Array[Button], level: int) -> void:
	if not glass.pour_to(level):
		return
	for option in controls:
		option.disabled = true
	_set_focus(null)
	_toast("")

func _show_s1_table(box: VBoxContainer, cfg: Dictionary) -> void:
	box.add_child(_panel_label("把看到的结果填进记录板", 25))
	box.add_child(_panel_label("先看倒牛奶的示范，再填另外两行。", 17))
	var advance := _station_primary(box, "带着记录去校园", func():
		s1_step = 1
		_show_s1()
	, false)
	var pickers: Array[OptionButton] = []
	var waiting: Array[Label] = []
	var head := _station_table_row(box)
	_station_table_cell(head, "事件", 1.0)
	_station_table_cell(head, "过程", 1.2)
	_station_table_cell(head, "反馈", 1.35)
	var opts: Array = cfg.get("feedbackOptions", [])
	for record in cfg.get("table", []):
		var id := str(record.get("id", ""))
		var row := _station_table_row(box)
		_station_table_cell(row, str(record.get("event", "")), 1.0)
		_station_table_cell(row, str(record.get("process", "")), 1.2)
		if record.get("demo", false):
			_station_table_cell(row, "示范 · 看到杯中液面的位置", 1.35)
			continue
		var picker := _station_picker(opts, str(s1_table.get(id, "")), func(choice: String):
			var previous := str(s1_table.get(id, ""))
			if previous != choice:
				GameState.push_undo({"kind": "s1_table", "row": id, "prev": previous})
				if choice == "":
					s1_table.erase(id)
				else:
					s1_table[id] = choice
			_station_picker_focus(pickers, advance, waiting)
		, "s1_table_" + id)
		var feedback := VBoxContainer.new()
		feedback.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		feedback.size_flags_stretch_ratio = 1.35
		row.add_child(feedback)
		var pending := _panel_label("待填写", 16)
		feedback.add_child(pending)
		feedback.add_child(picker)
		pickers.append(picker)
		waiting.append(pending)
	_station_picker_focus(pickers, advance, waiting)


func _show_s1_transfer(box: VBoxContainer, cfg: Dictionary) -> void:
	box.add_child(_panel_label("带一条校园反馈回去", 25))
	box.add_child(_panel_label("先挑一件校园里的事。再找过程和获得的信息。", 17))
	var submit := _station_primary(box, "提交本站", _submit_s1_evidence, false)
	var pickers: Array[OptionButton] = []
	var refresh := func(): _station_picker_focus(pickers, submit)
	pickers.append(_station_field_picker(box, "校园事件", cfg.get("campusEvents", []), "s1_campus_id", "s1_campus", refresh))
	pickers.append(_station_field_picker(box, "发现偏差后，怎么处理？", cfg.get("campusProcess", []), "s1_campus_proc", "s1_campus", refresh))
	pickers.append(_station_field_picker(box, "人获得了什么信息？", cfg.get("campusFeedback", []), "s1_campus_fb", "s1_campus", refresh))
	_station_more_action("回看记录板", func():
		s1_step = 0
		_show_s1()
	)
	refresh.call()


func _submit_s1_evidence() -> void:
	var payload := {
		"learnDone": s1_learn_done,
		"tableAnswers": s1_table,
		"campusEventId": s1_campus_id,
		"campusProcessId": s1_campus_proc,
		"campusFeedbackId": s1_campus_fb,
		"cupObservation": s1_cup_evidence,
	}
	ClassroomBridge.report_station("station1", payload)
	var ok: bool = await ClassroomBridge.state_sync_finished
	if not ok or screen != "station1":
		return
	if GameState.station_verified("station1"):
		FX.celebrate(
			root,
			"直饮台通关成功！",
			"★ 获得徽章：生活反馈发现者 ★",
			"本关学会了：日常事件中的反馈，是人通过看、摸、对比等方式从结果获得的信息，用来调整下一步做法！",
			"凯旋返回校园，前往值日室 →",
			func(): _show_map()
		)
	else:
		GameState.misses["station1"] = int(GameState.misses.get("station1", 0)) + 1
		var evidence: Dictionary = GameState.stations.get("station1", {}).get("evidence", {})
		if not evidence.get("e1_table", true):
			FX.guide_error(
				root, null,
				"记录板里还有一行没找准哦",
				"吹气降温或做练习题的「反馈」栏选得不够准确。",
				_miss_tip("station1") + "（注意：别把「过程」动作再选一遍！）",
				func():
					s1_step = 0
					_show_s1()
			)
		elif not evidence.get("e2_campus", true):
			FX.guide_error(
				root, null,
				"校园事件的搭配还没对上",
				"你选的「处理过程」和「获得的信息」没有和上面的校园事件对应起来。",
				"先读一遍你选的「校园事件」，再选属于同一件事的处理办法与反馈信息！"
			)
		else:
			FX.guide_error(root, null, "再检查一下本站答案", "有选项还不吻合。", _miss_tip("station1"))


func _station_table_row(box: VBoxContainer) -> HBoxContainer:
	var band := PanelContainer.new()
	box.add_child(band)
	var margin := MarginContainer.new()
	band.add_child(margin)
	for edge in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, 8)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	margin.add_child(row)
	return row


func _station_table_cell(row: HBoxContainer, copy: String, width_ratio: float) -> void:
	var cell := _panel_label(copy, 16)
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.size_flags_stretch_ratio = width_ratio
	cell.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(cell)


# ---------- S2 ----------
func _show_s2() -> void:
	screen = "station2"
	if not s2_learn_done:
		_station_learn("station2", func():
			s2_learn_done = true
			_show_s2()
		)
		return
	var box := _station_page("station2", ["接下委托", "检查设备", "判断谁反馈", "加装检测"], s2_step + 1)
	_station_review(box, "station2")
	_station_more_action("回看值日室片段", func():
		if _play_video_key("J"):
			s2_observe_played = true
	)
	var opts: Dictionary = GameState.config.get("stations", {}).get("s2", {}).get("options", {})
	match s2_step:
		0:
			_show_s2_inspection(box)
		1:
			_show_s2_observer(box, opts)
		2:
			_show_s2_sensor(box, opts)


func _show_s2_inspection(box: VBoxContainer) -> void:
	const DeviceView = preload("res://scripts/station_device_view.gd")
	var top_r := HBoxContainer.new()
	top_r.add_theme_constant_override("separation", 10)
	box.add_child(top_r)
	var title_l := _panel_label("进值日室查两条线索：洗衣机和微波炉", 23)
	title_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_r.add_child(title_l)
	var vid_j := Button.new()
	vid_j.text = "看值日室动画"
	vid_j.custom_minimum_size = Vector2(138, 34)
	vid_j.pressed.connect(func():
		if _play_video_key("J"):
			s2_observe_played = true
	)
	top_r.add_child(vid_j)

	var instruction := _panel_label("按顺序点选下方按钮，动手检查洗衣机和微波炉的工作结果！", 16)
	box.add_child(instruction)

	var btn_bar := HBoxContainer.new()
	btn_bar.add_theme_constant_override("separation", 10)
	box.add_child(btn_bar)
	var wash_btn := Button.new()
	wash_btn.custom_minimum_size = Vector2(170, 44)
	wash_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var oven_btn := Button.new()
	oven_btn.custom_minimum_size = Vector2(170, 44)
	oven_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var probe_btn := Button.new()
	probe_btn.custom_minimum_size = Vector2(170, 44)
	probe_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_bar.add_child(wash_btn)
	btn_bar.add_child(oven_btn)
	btn_bar.add_child(probe_btn)

	var device := DeviceView.new()
	box.add_child(device)
	var wash_note := _panel_label("① 洗衣机：等待检查……", 17)
	var meal_note := _panel_label("② 微波炉：等待检查……", 17)
	box.add_child(wash_note)
	var washer_evidence := _art("res://assets/learning/washed-sleeve.webp")
	washer_evidence.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	washer_evidence.custom_minimum_size.y = 128
	box.add_child(washer_evidence)
	washer_evidence.visible = s2_wash_done and not s2_oven_done
	box.add_child(meal_note)

	var target := 60
	var measured := FeedbackExperiment.sample_temperature(target, 0)
	var next := _station_primary(box, "两条线索查清！进入判断 →", func():
		s2_step = 1
		_show_s2()
	, s2_probe_done)

	var sync_buttons := func():
		wash_btn.text = "✓ 1. 洗衣机已查" if s2_wash_done else "1. 检查洗衣机"
		wash_btn.disabled = s2_wash_done
		oven_btn.text = "✓ 2. 微波炉已查" if s2_oven_done else "2. 启动并检查微波炉"
		oven_btn.disabled = (not s2_wash_done) or s2_oven_done
		probe_btn.text = "✓ 3. 已测 %d ℃" % measured if s2_probe_done else "3. 温度计测饭盒中心"
		probe_btn.disabled = (not s2_oven_done) or s2_probe_done
		if not s2_wash_done:
			UI.emphasize(wash_btn)
			_set_focus(wash_btn)
		elif not s2_oven_done:
			UI.emphasize(oven_btn)
			_set_focus(oven_btn)
		elif not s2_probe_done:
			UI.emphasize(probe_btn)
			_set_focus(probe_btn)
		else:
			next.disabled = false
			_set_focus(next)
		if s2_wash_done:
			wash_note.text = "✓ 洗衣机线索：定时停了，但爸爸检查衣服发现袖口还有泥点，只好再洗一遍！"
		if s2_probe_done:
			meal_note.text = "✓ 微波炉线索：计时响了，但小智测饭盒中心只有 %d ℃（期望 %d ℃），没热透！" % [measured, target]
		elif s2_oven_done:
			meal_note.text = "微波炉线索：提示音只说明时间到了，机器并不知道饭热没热透！快点 3. 测温度。"

	wash_btn.pressed.connect(func():
		wash_btn.disabled = true
		instruction.text = "滚筒正在转……看看洗完后的衣服干净了吗！"
		_station_visual("洗衣中", "等待检查衣服效果")
		device.play(DeviceView.Phase.WASH)
	)
	oven_btn.pressed.connect(func():
		oven_btn.disabled = true
		washer_evidence.hide()
		instruction.text = "微波炉按定时加热中……听听响铃时它知道温度吗？"
		_station_visual("计时中", "机器不知道饭盒温度")
		device.play(DeviceView.Phase.TIMER)
	)
	probe_btn.pressed.connect(func():
		probe_btn.disabled = true
		instruction.text = "小智把手持温度计探入饭盒中心……"
		_station_visual("测温中", "正在读取饭盒中心温度")
		device.play(DeviceView.Phase.PROBE, measured)
	)
	device.finished.connect(func(phase: int):
		if screen != "station2" or not device.is_inside_tree():
			return
		match phase:
			DeviceView.Phase.WASH:
				s2_wash_done = true
				washer_evidence.show()
				FX.play_chime_ok(self)
				instruction.text = "衣服还没洗净！洗衣机自己不知道。接着点「2. 启动并检查微波炉」！"
				_station_visual("袖口有泥点", "靠爸爸检查才发现", true)
			DeviceView.Phase.TIMER:
				s2_oven_done = true
				FX.play_chime_ok(self)
				instruction.text = "叮！计时到了。请点「3. 温度计测饭盒中心」看看热透没！"
				_station_visual("计时结束", "中心温度还不知道", true)
			DeviceView.Phase.PROBE:
				s2_probe_done = true
				s2_meal_clue = "值日室记录：这份饭中心测到 %d ℃，低于期望的 %d ℃。" % [measured, target]
				FX.play_chime_ok(self)
				instruction.text = "两条线索全拿到！两台机器自己都不知道效果，全靠人发现！"
				_station_visual("%d ℃" % measured, "期望 %d ℃ · 没热透" % target, true)
		sync_buttons.call()
	)
	sync_buttons.call()


func _show_s2_observer(box: VBoxContainer, opts: Dictionary) -> void:
	box.add_child(_panel_label("谁发现效果不对？", 25))
	var advance: Button
	advance = _station_primary(box, "试着让机器自己看", func():
		var errs: PackedStringArray = []
		if s2_q1 != "check_clothes":
			errs.append("· 第 1 题：回想洗衣机停了以后，袖口上的泥点是谁检查衣服才发现的？")
		if s2_q2 != "probe_food":
			errs.append("· 第 2 题：微波炉计时结束响铃后，中心只有 52℃ 是谁用温度计测出来的？")
		if s2_q3 != "need_human":
			errs.append("· 第 3 题：这两台普通设备自己知道洗净、热透了吗？都要靠谁获取反馈？")
		if not errs.is_empty():
			GameState.misses["station2"] = int(GameState.misses.get("station2", 0)) + 1
			FX.guide_error(
				self,
				advance,
				"判断还有偏差，先回看两条线索！",
				"\n".join(errs),
				"请把上面有误的选项改对后再点「试着让机器自己看」。"
			)
			return
		FX.play_chime_ok(self)
		_toast("✓ 判断准确！这两台设备都要靠人看效果，现在去给机器装上「眼睛」！")
		s2_step = 2
		_show_s2()
	, false)
	var pickers: Array[OptionButton] = []
	var refresh := func(): _station_picker_focus(pickers, advance)
	pickers.append(_station_field_picker(box, "爸爸怎么发现衣服没洗干净？", opts.get("q1", []), "s2_q1", "s2_q", refresh))
	pickers.append(_station_field_picker(box, "小智怎么发现食物没热透？", opts.get("q2", []), "s2_q2", "s2_q", refresh))
	pickers.append(_station_field_picker(box, "这两台设备靠谁取得反馈？", opts.get("q3", []), "s2_q3", "s2_q", refresh))
	_station_more_action("再查两台设备", func():
		s2_step = 0
		_show_s2()
	)
	refresh.call()


func _show_s2_sensor(box: VBoxContainer, opts: Dictionary) -> void:
	box.add_child(_panel_label("动手改造：给微波炉或洗衣机装上「检测装置」", 23))
	box.add_child(_panel_label("选一种设备（微波炉或洗衣机）安装正确检测装置，再配对它送回的数据！", 16))
	var bench := PanelContainer.new()
	var is_good_dev := s2_q4d in ["temp_sensor", "clean_sensor"]
	var is_bad_dev := (not s2_q4d.is_empty()) and (not is_good_dev)
	bench.add_theme_stylebox_override("panel", UI.box(
		Color("e3f3eb") if is_good_dev else (UI.WARN_BG if is_bad_dev else Color("fff2dd")),
		UI.TEAL if is_good_dev else (UI.WARN if is_bad_dev else Color("d9982c")),
		12, Vector2(16, 12)
	))
	box.add_child(bench)
	var bench_row := HBoxContainer.new()
	bench_row.add_theme_constant_override("separation", 14)
	bench.add_child(bench_row)
	var msg_text := ""
	if s2_q4d == "temp_sensor":
		msg_text = "✓ 微波炉改造成功：「我自己能知道食物加热的效果啦！」请在下方向它配对送回的数据。"
		_station_visual("已装温度检测", "微波炉自己能知道效果！", false)
	elif s2_q4d == "clean_sensor":
		msg_text = "✓ 洗衣机改造成功：「我自己能检测水质和干净程度啦！」请在下方向它配对送回的数据。"
		_station_visual("已装水质检测", "洗衣机自己能知道效果！", false)
	elif s2_q4d == "louder_beep":
		msg_text = "！ 改造失败：提示音开得再大，机器还是不知道饭热没热、衣服洗没洗净！"
		_station_visual("无反馈", "光靠响声测不到效果", true)
	elif s2_q4d == "drink_stand":
		msg_text = "！ 改造失败：换成直饮水图可帮不了洗衣机和微波炉检测效果！"
		_station_visual("无反馈", "装错了无关零件", true)
	else:
		msg_text = "当前设备：还没装检测装置，只能靠人眼看、手摸来检查。"
		_station_visual("待改造", "请选检测装置安装", false)
	var bench_msg := _panel_label(msg_text, 17)
	bench_msg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bench_row.add_child(bench_msg)
	if is_good_dev:
		var preview_path := "res://assets/learning/s2-microwave-sensor.webp" if s2_q4d == "temp_sensor" else "res://assets/learning/s2-washer-sensor.webp"
		var preview := _art(preview_path)
		preview.custom_minimum_size = Vector2(210, 118)
		bench_row.add_child(preview)

	box.add_child(_panel_label("第 1 步：选零件安装到设备（微波炉测温度 / 洗衣机测干净程度）", 16))
	var dev_flow := HFlowContainer.new()
	dev_flow.add_theme_constant_override("h_separation", 8)
	dev_flow.add_theme_constant_override("v_separation", 8)
	box.add_child(dev_flow)
	for opt in _shuffle_choices(opts.get("q4_device", []), "s2_dev_bench"):
		var oid := str(opt.get("id", ""))
		var btn := Button.new()
		btn.text = ("✓ " if s2_q4d == oid else "+ 安装：") + str(opt.get("text", ""))
		if s2_q4d == oid:
			if oid in ["temp_sensor", "clean_sensor"]:
				UI.emphasize(btn)
			else:
				UI.warn_button(btn)
		btn.pressed.connect(func():
			GameState.push_undo({"kind": "s2_q", "field": "s2_q4d", "prev": s2_q4d})
			s2_q4d = oid
			if oid in ["temp_sensor", "clean_sensor"]:
				FX.play_chime_ok(self)
			else:
				FX.play_error_tone(self)
			_show_s2()
		)
		dev_flow.add_child(btn)

	box.add_child(_panel_label("第 2 步：这个装置能送回什么反馈信息？", 16))
	var info_flow := HFlowContainer.new()
	info_flow.add_theme_constant_override("h_separation", 8)
	info_flow.add_theme_constant_override("v_separation", 8)
	box.add_child(info_flow)
	for opt in _shuffle_choices(opts.get("q4_info", []), "s2_info_bench"):
		var iid := str(opt.get("id", ""))
		var ibtn := Button.new()
		ibtn.text = ("✓ " if s2_q4i == iid else "+ ") + str(opt.get("text", ""))
		if s2_q4i == iid:
			UI.emphasize(ibtn)
		ibtn.pressed.connect(func():
			GameState.push_undo({"kind": "s2_q", "field": "s2_q4i", "prev": s2_q4i})
			s2_q4i = iid
			_show_s2()
		)
		info_flow.add_child(ibtn)

	var ready_submit := (not s2_q4d.is_empty()) and (not s2_q4i.is_empty())
	_station_primary(box, "提交本站改造方案", _submit_s2_evidence, ready_submit)
	_station_more_action("回看谁在判断", func():
		s2_step = 1
		_show_s2()
	)
	if is_bad_dev:
		FX.shake(bench, 8.0)


func _submit_s2_evidence() -> void:
	var payload := {
		"learnDone": s2_learn_done,
		"q1": s2_q1,
		"q2": s2_q2,
		"q3": s2_q3,
		"q4Device": s2_q4d,
		"q4Info": s2_q4i,
		"observePlayed": s2_observe_played,
		"mealObservation": s2_meal_clue,
	}
	ClassroomBridge.report_station("station2", payload)
	var ok: bool = await ClassroomBridge.state_sync_finished
	if not ok or screen != "station2":
		return
	if GameState.station_verified("station2"):
		FX.celebrate(
			root,
			"值日室改装通关成功！",
			"★ 获得徽章：智能设备改造师 ★",
			"本关学会了：普通开环设备靠人检查结果；装上检测装置把数据送回系统，机器就能自己知道效果！",
			"前往热餐台，动手画反馈流程图 →",
			func(): _show_map()
		)
	else:
		GameState.misses["station2"] = int(GameState.misses.get("station2", 0)) + 1
		var evidence: Dictionary = GameState.stations.get("station2", {}).get("evidence", {})
		if not evidence.get("e3_human", true):
			FX.guide_error(
				root, null,
				"「谁发现效果不对」还有一处没选准",
				"前面关于洗衣机和微波炉是谁在获取反馈的判断有误。",
				_miss_tip("station2"),
				func():
					s2_step = 1
					_show_s2()
			)
		elif not evidence.get("e4_device", true):
			FX.guide_error(
				root, null,
				"改装零件与送回的数据不配套！",
				"装「检测温度装置」应该送回「温度数据」；装「检测干净程度/水质装置」应该送回「干净程度/水质数据」，不能装无关零件或张冠李戴！",
				"检查第 1 步装的传感器和第 2 步选的数据是否是一对。"
			)
		else:
			FX.guide_error(root, null, "再检查一下改造方案", "请重新核对本题选择。", _miss_tip("station2"))


func _shuffle_choices(items: Array, salt: String) -> Array:
	var keyed: Array = []
	var sid := GameState.student_id if not GameState.student_id.is_empty() else "default"
	for idx in range(items.size()):
		var it = items[idx]
		var k := str(it.get("id", it.get("key", it.get("text", idx)))) if typeof(it) == TYPE_DICTIONARY else str(idx)
		var h := (sid + "|" + salt + "|" + k).sha256_text()
		keyed.append({"h": h, "v": it})
	keyed.sort_custom(func(a, b): return str(a["h"]) < str(b["h"]))
	var out: Array = []
	for pair in keyed:
		out.append(pair["v"])
	return out


func _station_picker(options: Array, selected: String, change: Callable, salt: String = "") -> OptionButton:
	var picker := OptionButton.new()
	picker.fit_to_longest_item = false
	picker.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	picker.custom_minimum_size.y = 38
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picker.add_item("请选择")
	var ordered := _shuffle_choices(options, salt) if not salt.is_empty() else options
	for option in ordered:
		var id := str(option.get("id", ""))
		picker.add_item(str(option.get("text", option.get("event", ""))))
		var idx := picker.item_count - 1
		picker.set_item_metadata(idx, id)
		if id == selected:
			picker.select(idx)
	picker.item_selected.connect(func(idx: int):
		change.call(str(picker.get_item_metadata(idx)) if idx > 0 else "")
	)
	return picker


func _station_field_picker(box: VBoxContainer, title: String, options: Array, field: String, kind: String, refresh: Callable) -> OptionButton:
	var group := VBoxContainer.new()
	group.add_theme_constant_override("separation", 4)
	box.add_child(group)
	group.add_child(_panel_label(title, 17))
	var picker := _station_picker(options, str(get(field)), func(choice: String):
		var previous := str(get(field))
		if previous != choice:
			GameState.push_undo({"kind": kind, "field": field, "prev": previous})
			set(field, choice)
		refresh.call()
	, kind + "_" + field)
	group.add_child(picker)
	return picker


func _station_picker_focus(pickers: Array[OptionButton], next: Button, waiting: Array[Label] = []) -> void:
	var active: OptionButton
	for i in pickers.size():
		var picker := pickers[i]
		if picker.selected <= 0 and active == null:
			active = picker
		var available := picker.selected > 0 or picker == active
		if waiting.is_empty():
			picker.get_parent().visible = available
		else:
			picker.visible = available
			waiting[i].visible = not available
	next.disabled = active != null or pickers.is_empty()
	_set_focus(next if active == null else active)


# ---------- S3 ----------
const FeedbackExperiment := preload("res://scripts/feedback_experiment.gd")
const FeedbackRunView := preload("res://scripts/feedback_run_view.gd")
const FeedbackFlowCanvas := preload("res://scripts/feedback_flow_canvas.gd")
const S3_STAGES := ["体验无反馈", "动手画反馈流程图", "核验提交"]
var s3_flow_passed: bool = false


func _show_s3() -> void:
	screen = "station3"
	if not s3_learn_done:
		_station_learn("station3", func():
			s3_learn_done = true
			_show_s3()
		)
		return
	s3_phase = clampi(s3_phase, 0, S3_STAGES.size() - 1)
	var box := _station_page("station3", S3_STAGES, s3_phase)
	_station_review(box, "station3")
	_station_more_action("看闭环控温动画", func():
		if _play_video_key("S3_LOOP"):
			s3_sim_played = true
	)
	_station_more_action("看回边原理动画", func():
		if _play_video_key("K"):
			s3_edge_played = true
	)
	_station_more_action("看凉热对照动画", func():
		if _play_video_key("L"):
			s3_sim_played = true
	)
	match s3_phase:
		0: _s3_render_open_loop_demo(box)
		1: _s3_render_flow_workshop(box)
		_: _s3_render_verification(box)


func _s3_render_open_loop_demo(box: VBoxContainer) -> void:
	box.add_child(_panel_label("动手试一试：老微波炉为什么会一直加热不停？", 23))
	box.add_child(_panel_label("这台无反馈老微波炉只看定时，不测温度。现在饭盒已经是 60 ℃，你再按一次加热试试！", 16))
	var card := PanelContainer.new()
	var is_over := s3_old_oven_temp > 60
	card.add_theme_stylebox_override("panel", UI.box(UI.WARN_BG if is_over else UI.SAND, UI.WARN if is_over else UI.LINE, 12, Vector2(16, 14)))
	box.add_child(card)
	var cc := VBoxContainer.new()
	cc.add_theme_constant_override("separation", 6)
	card.add_child(cc)
	var temp_lbl := _panel_label("饭盒当前温度：%d ℃ （期望目标：60 ℃）" % s3_old_oven_temp, 22)
	temp_lbl.add_theme_color_override("font_color", UI.WARN if is_over else UI.TEAL)
	cc.add_child(temp_lbl)
	var desc_lbl := _panel_label(
		"！ 过热警报！老微波炉没有检测温度也没有回边，你按了 %d 次它就一直猛热到 %d ℃！" % [s3_old_oven_taps, s3_old_oven_temp]
		if is_over else
		"点下方按钮启动老微波炉，看看已经 60 ℃ 的饭盒会不会自动停下来！",
		16
	)
	cc.add_child(desc_lbl)
	var action_row := HBoxContainer.new()
	action_row.add_theme_constant_override("separation", 10)
	box.add_child(action_row)
	var heat_btn := Button.new()
	heat_btn.text = "点此体验：老微波炉再加热 10 秒"
	heat_btn.custom_minimum_size = Vector2(260, 44)
	if not is_over:
		UI.emphasize(heat_btn)
	else:
		UI.warn_button(heat_btn)
	heat_btn.pressed.connect(func():
		s3_old_oven_taps += 1
		s3_old_oven_temp = mini(98, s3_old_oven_temp + 16)
		FX.play_error_tone(self)
		_show_s3()
	)
	action_row.add_child(heat_btn)
	var vid_k := Button.new()
	vid_k.text = "看回边原理动画"
	vid_k.custom_minimum_size = Vector2(150, 44)
	vid_k.pressed.connect(func():
		if _play_video_key("K"):
			s3_edge_played = true
	)
	action_row.add_child(vid_k)
	_station_visual("%d ℃" % s3_old_oven_temp, "无反馈：过热啦！" if is_over else "饭盒已到 60 ℃", is_over)
	if is_over:
		FX.shake(card, 9.0)
	_station_primary(box, "去动手画「含反馈的流程图」→", func():
		s3_diagnostic["prediction"] = "继续加热"
		s3_diagnostic["diagnosis"] = "not_used"
		_s3_open_phase(1)
	, is_over)


func _s3_render_flow_workshop(box: VBoxContainer) -> void:
	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 8)
	box.add_child(title_row)
	var title_lbl := _panel_label("动手画：含反馈的微波炉工作过程示意图", 20)
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(title_lbl)
	var k_btn := Button.new()
	k_btn.text = "看回边原理"
	k_btn.custom_minimum_size = Vector2(114, 34)
	k_btn.pressed.connect(func():
		if _play_video_key("K"):
			s3_edge_played = true
	)
	title_row.add_child(k_btn)
	var loop_vid_btn := Button.new()
	loop_vid_btn.text = "看闭环动画"
	loop_vid_btn.custom_minimum_size = Vector2(114, 34)
	loop_vid_btn.pressed.connect(func():
		if _play_video_key("S3_LOOP"):
			s3_sim_played = true
	)
	title_row.add_child(loop_vid_btn)
	var canvas_ctrl := FeedbackFlowCanvas.new()
	canvas_ctrl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(canvas_ctrl)
	if not s3_canvas_snapshot.is_empty():
		canvas_ctrl.restore_state(s3_canvas_snapshot)
	var next_btn := _station_primary(box, "✓ 闭环流程图已画通！进入核验 →" if s3_flow_passed else "试跑两组通过后，去核验 →", func():
		_s3_open_phase(2)
	, s3_flow_passed)
	_station_visual("%d ℃ 目标" % s3_setpoint, "画通闭环并试跑两组", false)
	canvas_ctrl.diagram_changed.connect(func(st: Dictionary):
		s3_canvas_snapshot = st.duplicate(true)
		s3_input = str(st.get("input", ""))
		s3_compute = str(st.get("compute", ""))
		s3_output = str(st.get("output", ""))
		s3_detect = bool(st.get("detect", false))
		s3_edge = bool(st.get("edgeBack", false))
		s3_replaced = bool(st.get("replacedSetpoint", false))
		s3_setpoint = int(st.get("targetTemp", 60))
		s3_flow_passed = bool(st.get("isComplete", false)) and int(st.get("simCasesPassed", 0)) >= 2
		_station_visual("%d ℃ 自动停" % s3_setpoint if s3_flow_passed else "%d ℃ 目标" % s3_setpoint, "闭环反馈生效" if s3_flow_passed else "请补齐流程图并试跑", false)
		if is_instance_valid(next_btn):
			next_btn.disabled = not s3_flow_passed
			next_btn.text = "✓ 闭环流程图已画通！进入核验 →" if s3_flow_passed else "试跑两组通过后，去核验 →"
			if s3_flow_passed:
				_set_focus(next_btn)
	)
	canvas_ctrl.sim_verified.connect(func(ok: bool, summary: String):
		if ok:
			s3_flow_passed = true
			s3_diagnostic["explanation"] = "compared"
			s3_lab_results[0] = FeedbackExperiment.run_trial(s3_setpoint, 0, _s3_control_plan())
			s3_lab_results[1] = FeedbackExperiment.run_trial(s3_setpoint, 1, _s3_control_plan())
			_station_visual("%d ℃ 自动停" % s3_setpoint, "两组闭环试跑通过！", false)
			_toast("太棒了！你画的反馈流程图两组试跑全部成功！")
		elif summary.begins_with("FAIL:"):
			var err_reason := summary.substr(5)
			_station_visual("试跑过热！", "流程图还缺关键环节", true)
			FX.guide_error(root, canvas_ctrl, "闭环试跑过热失败！", err_reason, "先按提示把对应方框积木选对，并把右侧与左侧两组小点连成闭合回路，再点试跑！")
		elif summary.begins_with("正在运行"):
			_station_visual("运行中", "沿流程图动态测试", false)
		else:
			_station_visual("还差一组", summary.left(14), false)
	)


func _s3_open_phase(phase: int) -> void:
	s3_phase = phase
	_toast("")
	_show_s3()


func _s3_render_prediction(box: VBoxContainer) -> void:
	box.add_child(_panel_label("饭已经热到 60 ℃，机器会停吗？", 27))
	var clue := s2_meal_clue if not s2_meal_clue.is_empty() else "值日室的小智发现，响铃时饭盒还可能是凉的。"
	box.add_child(_panel_label(clue, 18))
	box.add_child(_panel_label("切换到恰好 60 ℃ 的测试样本。先猜原方案会发哪条指令。", 18))
	_s3_comparison_card(box, "这次要测", ["期望 60 ℃", "食物实测 60 ℃", "计时还未结束"])
	_s3_choice(box, "继续加热", func(): _s3_predict("继续加热"))
	_s3_choice(box, "停止加热", func(): _s3_predict("停止加热"))


func _s3_predict(answer: String) -> void:
	s3_diagnostic["prediction"] = answer
	_s3_open_phase(1)


func _s3_render_original(box: VBoxContainer) -> void:
	box.add_child(_panel_label("让原方案跑一次", 27))
	box.add_child(_panel_label("你的预测是「%s」。对照温度计和机器的指令。" % s3_diagnostic.get("prediction", ""), 18))
	var before: Dictionary = s3_diagnostic.get("beforeTrial", {})
	if before.is_empty():
		var original := {
			"input": "setpoint_temp", "output": "heat_or_not",
			"detect": true, "edgeBack": false, "compute": "time_only",
			"replacedSetpoint": false,
		}
		_s3_run_button(box, "试跑原方案", original, 1, func(trial: Dictionary):
			s3_draft_plan = original
			s3_diagnostic["beforeTrial"] = trial
			s3_detect = true
			s3_edge = false
			s3_compute = "time_only"
			s3_replaced = false
			_show_s3()
		)
		return
	_s3_comparison_card(box, "运行记录", [
		"温度计读到 %d ℃" % before["detected"],
		"计算端读的是剩余时间",
		"原方案发出「%s」" % before["command"],
		"本轮模型温度升到 %d ℃" % before["timerNext"],
	])
	_station_visual("%d ℃" % before["detected"], before["command"], true)
	_station_primary(box, "找出问题", func(): _s3_open_phase(2))


func _s3_render_diagnosis(box: VBoxContainer) -> void:
	box.add_child(_panel_label("设备为什么还在加热？", 27))
	box.add_child(_panel_label("温度计已有读数，试跑时设备仍然只看剩余时间。", 18))
	for item in _shuffle_choices([
		{"key": "not_detected", "text": "温度计还没测到温度", "reason": "not_detected"},
		{"key": "not_used", "text": "温度读数没有参与计算", "reason": "not_used"},
		{"key": "quiet", "text": "声音太小，设备没听见", "reason": "quiet"},
	], "s3_diag"):
		var reason := str(item["reason"])
		_s3_choice(box, str(item["text"]), func(): _s3_check_diagnosis(reason))


func _s3_check_diagnosis(reason: String) -> void:
	if not s3_diagnostic.has("firstDiagnosis"):
		s3_diagnostic["firstDiagnosis"] = reason
	if reason != "not_used":
		_toast("再看运行记录。温度计已经读到了数，计算端读的是什么？")
		return
	s3_diagnostic["diagnosis"] = reason
	_s3_open_phase(3)


func _s3_render_return_path(box: VBoxContainer) -> void:
	var cfg: Dictionary = GameState.config.get("stations", {}).get("s3", {})
	if s3_input.is_empty():
		box.add_child(_panel_label("输入端要保留哪个设定？", 27))
		box.add_child(_panel_label("小安希望饭盒达到 60 ℃。把这条要求放进图里。", 18))
		for option in _shuffle_choices(cfg.get("inputOptions", []), "s3_input"):
			_s3_choice(box, str(option["text"]), _s3_choose_plan_field.bind("s3_input", str(option["id"])))
		return
	if s3_output.is_empty():
		box.add_child(_panel_label("机器最后需要控制什么？", 27))
		box.add_child(_panel_label("想一想。哪种指令能改变饭盒的温度？", 18))
		for option in _shuffle_choices(cfg.get("outputOptions", []), "s3_output"):
			_s3_choice(box, str(option["text"]), _s3_choose_plan_field.bind("s3_output", str(option["id"])))
		return
	box.add_child(_panel_label("把实测温度送到哪里？", 27))
	_s3_plan_summary(box)
	for item in _shuffle_choices([
		{"key": "indicator", "text": "只送到提示灯", "dest": "indicator"},
		{"key": "calculate", "text": "送回计算端", "dest": "calculate"},
		{"key": "display", "text": "只显示在外壳上", "dest": "display"},
	], "s3_return"):
		var dest := str(item["dest"])
		_s3_choice(box, str(item["text"]), func(): _s3_connect_return(dest))


func _s3_choose_plan_field(field: String, value: String) -> void:
	var expected := "setpoint_temp" if field == "s3_input" else "heat_or_not"
	if not s3_diagnostic.has(field + "First"):
		s3_diagnostic[field + "First"] = value
	if value != expected:
		_toast("回看小安的温度要求。" if field == "s3_input" else "响一声会直接改变食物温度吗？")
		return
	_s3_change_plan(field, value)
	_toast("")
	_show_s3()


func _s3_connect_return(destination: String) -> void:
	if not s3_diagnostic.has("firstReturn"):
		s3_diagnostic["firstReturn"] = destination
	if destination != "calculate":
		_toast("想一想。哪个环节决定继续加热还是停止？")
		return
	_s3_change_plan("s3_edge", true)
	s3_diagnostic["returnTo"] = destination
	if s3_compute == "compare_then_command":
		s3_lab_case = 1
		_s3_open_phase(5)
	else:
		_s3_open_phase(4)


func _s3_render_rule(box: VBoxContainer) -> void:
	box.add_child(_panel_label("有了两种温度，用哪条规则？", 27))
	_s3_plan_summary(box)
	var cfg: Dictionary = GameState.config.get("stations", {}).get("s3", {})
	for option in _shuffle_choices(cfg.get("computeOptions", []), "s3_compute"):
		var rule := str(option["id"])
		_s3_choice(box, str(option["text"]), func():
			_s3_change_plan("s3_compute", rule)
			s3_replaced = rule == "replace_setpoint"
			s3_lab_case = 1
			_s3_open_phase(5)
		)


func _s3_change_plan(field: String, value: Variant) -> void:
	var previous: Variant = get(field)
	if previous == value:
		return
	GameState.push_undo({"kind": "s3_field", "field": field, "prev": previous, "phase": s3_phase})
	set(field, value)
	s3_lab_results.clear()
	s3_diagnostic.erase("explanation")
	s3_two.clear()


func _s3_render_retest(box: VBoxContainer) -> void:
	var measured := FeedbackExperiment.sample_temperature(s3_setpoint, s3_lab_case)
	box.add_child(_panel_label("复测 · 食物 %d ℃" % measured, 27))
	box.add_child(_panel_label("期望仍是 %d ℃。看设备如何决定是否继续加热。" % s3_setpoint, 18))
	var trial: Dictionary = s3_lab_results.get(s3_lab_case, {})
	if trial.is_empty():
		var sample := s3_lab_case
		_s3_run_button(box, "运行这一组", _s3_control_plan(), sample, func(record: Dictionary):
			s3_lab_results[sample] = record
			_show_s3()
		)
		return
	if s3_lab_case == 1:
		_s3_show_equal_records(box, trial)
	else:
		_s3_comparison_card(box, "这组运行记录", _s3_trial_lines(trial))
	_station_visual("%d ℃" % trial["temperature"], str(trial["command"]), trial["command"] == "继续加热")
	if not trial["valid"]:
		_station_primary(box, "修改比较规则", func(): _s3_open_phase(4))
	elif not _s3_has_valid_trial():
		_station_primary(box, "再测低于期望的一组", func():
			s3_lab_case = 0
			_show_s3()
		)
	else:
		_station_primary(box, "用记录解释", func(): _s3_open_phase(6))


func _s3_run_button(box: VBoxContainer, caption: String, plan: Dictionary, sample: int, save: Callable) -> void:
	var scene := FeedbackRunView.new()
	box.add_child(scene)
	_station_primary(box, caption, func():
		var action := station_action_shelf.get_child(0) as Button
		action.disabled = true
		action.text = "正在运行…"
		var trial := FeedbackExperiment.run_trial(s3_setpoint, sample, plan)
		scene.completed.connect(func():
			if scene.is_inside_tree():
				save.call(trial)
		, CONNECT_ONE_SHOT)
		scene.play_trial(trial, plan)
	)


func _s3_render_explanation(box: VBoxContainer) -> void:
	box.add_child(_panel_label("同是 60 ℃，为什么这次会停？", 25))
	_s3_show_equal_records(box, s3_lab_results.get(1, {}))
	var low: Dictionary = s3_lab_results.get(0, {})
	if not low.is_empty():
		box.add_child(_panel_label("再看另一组。%s，设备%s。" % [low["comparison"], low["command"]], 16))
	for item in _shuffle_choices([
		{"key": "timer", "text": "剩余时间刚好用完了", "reason": "timer"},
		{"key": "compared", "text": "实测值送回，与期望值比较后已达到", "reason": "compared"},
		{"key": "sensor_only", "text": "只要测到温度就应该停", "reason": "sensor_only"},
	], "s3_explain"):
		var reason := str(item["reason"])
		_s3_choice(box, str(item["text"]), func(): _s3_check_explanation(reason))


func _s3_check_explanation(reason: String) -> void:
	if not s3_diagnostic.has("firstExplanation"):
		s3_diagnostic["firstExplanation"] = reason
	if reason != "compared":
		_toast("用两组记录核对。两次都有读数，设备为什么发不同的指令？")
		return
	s3_diagnostic["explanation"] = reason
	_s3_open_phase(7)


func _s3_render_verification(box: VBoxContainer) -> void:
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 8)
	box.add_child(top_bar)
	var heading := _panel_label("最后一步：比无反馈原图多出了哪两个过程？", 22)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(heading)
	var back_draw := Button.new()
	back_draw.text = "← 返回修改流程图"
	back_draw.pressed.connect(func(): _s3_open_phase(1))
	top_bar.add_child(back_draw)

	var summary := PanelContainer.new()
	summary.add_theme_stylebox_override("panel", UI.box(Color("e6f5ee"), UI.TEAL, 10, Vector2(14, 10)))
	box.add_child(summary)
	summary.add_child(_panel_label("✓ 你的含反馈流程图已通过「凉饭自动加热到 %d℃ 停」与「热饭自动不加热」两组闭环测试！" % s3_setpoint, 16))

	var vid_row := HBoxContainer.new()
	vid_row.add_theme_constant_override("separation", 10)
	box.add_child(vid_row)
	var vid_l := Button.new()
	vid_l.text = "看凉饭 vs 热饭对照动画"
	vid_l.pressed.connect(func():
		if _play_video_key("L"):
			s3_sim_played = true
	)
	vid_row.add_child(vid_l)
	var opt_note := _panel_label("（选看，帮你加深理解）", 14)
	opt_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opt_note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	vid_row.add_child(opt_note)

	box.add_child(_panel_label("请勾选具备反馈的微波炉比原图新增加的两个关键过程（选 2 项）：", 17))
	var cfg: Dictionary = GameState.config.get("stations", {}).get("s3", {})
	var picks := VBoxContainer.new()
	picks.add_theme_constant_override("separation", 8)
	box.add_child(picks)
	for option in _shuffle_choices(cfg.get("twoProcessOptions", []), "s3_two"):
		var choice := CheckBox.new()
		var id := str(option["id"])
		choice.text = "  " + str(option["text"])
		choice.custom_minimum_size.y = 44
		choice.button_pressed = id in s3_two
		picks.add_child(choice)
		choice.toggled.connect(func(checked: bool):
			if checked and id not in s3_two:
				s3_two.append(id)
			elif not checked:
				s3_two.erase(id)
			_update_s3_verify_button(primary_s3_verify)
		)
	_station_visual("已画通闭环", "选出新增的两个过程", false)
	primary_s3_verify = _station_primary(box, "提交核验", _s3_activate_verification, false)
	_update_s3_verify_button(primary_s3_verify)


var primary_s3_verify: Button


func _update_s3_verify_button(button: Button) -> void:
	button.text = "提交核验" if s3_two.size() == 2 else "请先勾选 2 个过程（已选 %d / 2）" % s3_two.size()
	button.disabled = s3_two.size() != 2
	if not button.disabled:
		_set_focus(button)
	else:
		_set_focus(null)


func _s3_activate_verification() -> void:
	_submit_s3_final()


func _s3_choice(box: VBoxContainer, copy: String, action: Callable) -> void:
	var button := Button.new()
	button.text = copy
	button.custom_minimum_size.y = 44
	button.pressed.connect(action)
	box.add_child(button)


func _s3_plan_summary(box: VBoxContainer) -> void:
	var flow := HBoxContainer.new()
	box.add_child(flow)
	_s3_comparison_card(flow, "输入", ["期望值 60 ℃"])
	_s3_flow_arrow(flow)
	var command_source := "按剩余时间" if s3_compute == "time_only" else "按温度读数"
	if s3_compute == "compare_then_command":
		command_source = "比较实测与期望"
	_s3_comparison_card(flow, "计算", [command_source])
	_s3_flow_arrow(flow)
	_s3_comparison_card(flow, "输出", ["控制加热或停止"])
	var path := "食物温度 → 检测 → 回传到计算端" if s3_edge else "食物温度 → 检测 · 读数还没回传"
	box.add_child(_panel_label(path, 16))


func _s3_flow_arrow(flow: HBoxContainer) -> void:
	var arrow := _panel_label("→", 20)
	arrow.autowrap_mode = TextServer.AUTOWRAP_OFF
	arrow.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	flow.add_child(arrow)


func _s3_show_equal_records(box: VBoxContainer, revisited: Dictionary) -> void:
	var before: Dictionary = s3_diagnostic.get("beforeTrial", {})
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 9)
	box.add_child(row)
	_s3_comparison_card(row, "改图前", [
		"食物实测 60 ℃",
		"计算端只读时间",
		"指令 %s" % before.get("command", "尚未运行"),
		"本轮模型温度 %d ℃" % before.get("timerNext", 60),
	])
	_s3_comparison_card(row, "改图后", _s3_trial_lines(revisited))


func _s3_comparison_card(parent: Container, title: String, lines: Array) -> void:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", UI.box(UI.SAND, UI.LINE, 11))
	parent.add_child(panel)
	var card := VBoxContainer.new()
	card.add_theme_constant_override("separation", 4)
	panel.add_child(card)
	card.add_child(_panel_label(title, 19))
	for line in lines:
		card.add_child(_panel_label(str(line), 16))


func _s3_trial_lines(trial: Dictionary) -> Array:
	if trial.is_empty():
		return ["等你运行"]
	var lines := [
		"温度计读到 %d ℃" % trial["temperature"],
		str(trial["comparison"]),
		"指令 %s" % trial["command"],
	]
	if trial["nextDetection"] != null:
		lines.append("再次检测 %d ℃" % trial["nextDetection"])
	return lines


func _s3_has_valid_trial() -> bool:
	for sample in [0, 1]:
		var trial: Dictionary = s3_lab_results.get(sample, {})
		if not trial.get("valid", false) or trial["target"] != s3_setpoint:
			return false
	return true


func _s3_step_tip() -> String:
	var tips := [
		"点按钮体验老微波炉无反馈过热，再进入下一步画图。",
		"点画布空框填积木，再把两组小点连成闭环后点试跑！",
		"勾选具备反馈的微波炉新增加的两个过程，然后提交核验。",
	]
	return tips[clampi(s3_phase, 0, tips.size() - 1)]


func _s3_control_plan() -> Dictionary:
	return {
		"input": s3_input,
		"output": s3_output,
		"detect": s3_detect,
		"edgeBack": s3_edge,
		"compute": s3_compute,
		"replacedSetpoint": s3_replaced,
	}


func _submit_s3_final() -> void:
	if not _s3_has_valid_trial() or not s3_diagnostic.has("explanation"):
		FX.guide_error(root, null, "还没有完成两组闭环试跑", "请先回到流程图画布完成「凉饭」和「热饭」两组试跑验证。", "点下方按钮返回流程图画布完成试跑！", func(): _s3_open_phase(1))
		return
	primary_s3_verify.disabled = true
	var payload := _s3_control_plan()
	payload.merge({
		"learnDone": s3_learn_done,
		"diagramKind": "microwave",
		"twoProcesses": s3_two,
		"simPlayed": s3_sim_played,
		"edgeVideoPlayed": s3_edge_played,
		"setpoint": s3_setpoint,
		"draftPlan": s3_draft_plan,
		"feedbackTrials": s3_lab_results.values(),
		"diagnosticEvidence": s3_diagnostic,
	})
	ClassroomBridge.report_station("station3", payload)
	var ok: bool = await ClassroomBridge.state_sync_finished
	if not ok or screen != "station3":
		return
	if GameState.station_verified("station3"):
		FX.celebrate(
			root,
			"热餐台闭环大通关成功！",
			"★ 获得徽章：反馈流程图大师 ★",
			"本关学会了：含反馈的控制系统多了「检测」和「比较」两个关键过程，并通过「回边」把结果送回，才能自动调整不过热！",
			"三站全通！前往考核席迎接最后挑战 →",
			func(): _show_map()
		)
	else:
		GameState.misses["station3"] = int(GameState.misses.get("station3", 0)) + 1
		_update_s3_verify_button(primary_s3_verify)
		FX.guide_error(
			root, null,
			"勾选的两个过程不对哦",
			"想一想刚才你在微波炉流程图中新加了什么模块，又怎么改了「计算」框里的规则？",
			"给外壳换颜色并不会影响温度控制，应勾选与「检测温度」和「与期望值比较」相关的两项！"
		)


# ---------- Exam ----------
func _show_exam() -> void:
	screen = "exam"
	_clear_stage()
	var art := _art("res://assets/locked/MB-01.png")
	art.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	art.modulate = Color("68756a")
	stage.add_child(art)
	var desk := PanelContainer.new()
	desk.add_theme_stylebox_override("panel", UI.box(UI.PAPER, UI.LINE, 16, Vector2(24, 14)))
	desk.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	desk.offset_left = 122
	desk.offset_right = -122
	desk.offset_top = 15
	desk.offset_bottom = -15
	stage.add_child(desk)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	desk.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 8)
	scroll.add_child(box)
	if exam_questions.is_empty():
		var l := Label.new()
		l.text = "题库加载中或未开考"
		box.add_child(l)
		_nav_back(box)
		return
	if exam_index >= exam_questions.size():
		var layer := Label.new()
		layer.text = "基础层已全部答完！" if not exam_include_challenge else "基础层与挑战层已全部答完！"
		layer.add_theme_font_size_override("font_size", 24)
		box.add_child(layer)
		var done := Label.new()
		done.text = "现在可以交卷查看得分和解析；挑战层只加分，不影响基础达标。"
		box.add_child(done)
		var submit := Button.new()
		submit.text = "立即交卷，查看得分"
		submit.custom_minimum_size.y = 46
		UI.emphasize(submit)
		submit.pressed.connect(func():
			submit.disabled = true
			ClassroomBridge.submit_exam(exam_responses, true)
			var ok: bool = await ClassroomBridge.state_sync_finished
			if is_instance_valid(submit):
				submit.disabled = false
			if not ok:
				return
			_show_exam_result()
		)
		box.add_child(submit)
		_set_focus(submit)
		if not exam_include_challenge:
			var ch := Button.new()
			ch.text = "解锁挑战层（只加分）"
			ch.pressed.connect(func():
				exam_include_challenge = true
				ClassroomBridge.exam_paper(true)
			)
			box.add_child(ch)
		var back_q := Button.new()
		back_q.text = "回上一题"
		back_q.pressed.connect(func():
			if exam_index > 0:
				exam_index -= 1
				_show_exam()
		)
		box.add_child(back_q)
		_nav_back(box)
		return
	var q: Dictionary = exam_questions[exam_index]
	var tier := str(q.get("tier", "base"))
	var tier_lab := Label.new()
	if tier == "challenge":
		tier_lab.text = "挑战层 · 只加分"
		tier_lab.modulate = Color(0.55, 0.35, 0.1)
	else:
		tier_lab.text = "基础层"
		tier_lab.modulate = Color(0.15, 0.45, 0.4)
	tier_lab.add_theme_font_size_override("font_size", 18)
	box.add_child(tier_lab)
	var head := Label.new()
	head.text = "第 %d／%d 题" % [exam_index + 1, exam_questions.size()]
	box.add_child(head)
	var prompt := Label.new()
	prompt.text = str(q.get("prompt"))
	prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	prompt.add_theme_font_size_override("font_size", 20)
	box.add_child(prompt)
	# 作图题：按题库 diagramRef／diagramKind 选底图；禁止直饮水图；S3-01 不得冒充含反馈
	_attach_exam_diagram(box, q)
	var qid := str(q.get("id"))
	var answered = exam_responses.has(qid)
	if q.get("type") in ["single_choice", "judgment"]:
		for o in q.get("options", []):
			var b := Button.new()
			var oid := str(o.get("id"))
			b.text = str(o.get("text"))
			# 未作答零高亮；已答仅回显已选项
			if answered and str(exam_responses.get(qid)) == oid:
				b.text = "✓ " + b.text
				b.modulate = Color(0.85, 1.0, 0.9)
			b.pressed.connect(func(sel=oid):
				GameState.push_undo({"kind": "exam", "qid": qid, "prev_index": exam_index})
				exam_responses[qid] = sel
				exam_index += 1
				_show_exam()
			)
			box.add_child(b)
	elif q.get("type") in ["order", "blocks"]:
		var cards: Array = q.get("cards", [])
		var order: Array = []
		var tip := Label.new()
		tip.text = "按合理顺序依次点选下方积木卡片拼装（全部选完自动进入下一题）："
		box.add_child(tip)
		var seq_panel := PanelContainer.new()
		seq_panel.add_theme_stylebox_override("panel", UI.box(UI.SAND, UI.LINE, 10, Vector2(12, 8)))
		box.add_child(seq_panel)
		var seq_lbl := _panel_label("已拼顺序：（还没选积木）", 16)
		seq_lbl.add_theme_color_override("font_color", UI.TEAL)
		seq_panel.add_child(seq_lbl)
		var row := HFlowContainer.new()
		row.add_theme_constant_override("h_separation", 10)
		row.add_theme_constant_override("v_separation", 8)
		box.add_child(row)
		var card_btns: Array[Button] = []
		var picked_btns: Array[Button] = []
		var update_seq := func():
			if order.is_empty():
				seq_lbl.text = "已拼顺序：（还没选积木）"
			else:
				var parts: Array[String] = []
				for idx_s in range(order.size()):
					parts.append("[%d] %s" % [idx_s + 1, str(order[idx_s])])
				seq_lbl.text = "已拼顺序：" + "  →  ".join(parts)
		for c in cards:
			var b := Button.new()
			b.text = "【积木】" + str(c.get("text", c))
			b.custom_minimum_size.y = 42
			b.pressed.connect(func(t=str(c.get("text", c)), btn=b):
				order.append(t)
				picked_btns.append(btn)
				btn.disabled = true
				update_seq.call()
				if order.size() == cards.size():
					GameState.push_undo({"kind": "exam", "qid": qid, "prev_index": exam_index})
					exam_responses[qid] = order.duplicate()
					exam_index += 1
					_show_exam()
			)
			row.add_child(b)
			card_btns.append(b)
		var b_ops := HBoxContainer.new()
		b_ops.add_theme_constant_override("separation", 10)
		box.add_child(b_ops)
		var undo_blk := Button.new()
		undo_blk.text = "← 撤回上一块"
		undo_blk.pressed.connect(func():
			if order.is_empty():
				return
			order.pop_back()
			var last_btn: Button = picked_btns.pop_back()
			if is_instance_valid(last_btn):
				last_btn.disabled = false
			update_seq.call()
		)
		b_ops.add_child(undo_blk)
		var reset_q := Button.new()
		reset_q.text = "重选本题"
		reset_q.pressed.connect(func():
			order.clear()
			picked_btns.clear()
			for cb in card_btns:
				cb.disabled = false
			update_seq.call()
		)
		b_ops.add_child(reset_q)
	elif q.get("type") == "match":
		var left: Array = q.get("left", [])
		var right: Array = q.get("right", [])
		var info := Label.new()
		info.text = "请看当前待配对的题目，再点下方最匹配的选项："
		box.add_child(info)
		var state := {"i": 0, "map": {}, "history": []}
		var cur_panel := PanelContainer.new()
		cur_panel.add_theme_stylebox_override("panel", UI.box(Color("e6f5ee"), UI.TEAL, 10, Vector2(14, 10)))
		box.add_child(cur_panel)
		var cur := _panel_label("", 19)
		cur.add_theme_color_override("font_color", UI.FOREST)
		cur_panel.add_child(cur)
		var paired_lbl := _panel_label("已配对：（暂无）", 15)
		paired_lbl.add_theme_color_override("font_color", UI.MUTED)
		box.add_child(paired_lbl)
		var update_match_ui := func():
			var idx_m := int(state["i"])
			if idx_m < left.size():
				cur.text = "当前第 %d / %d 项：%s" % [idx_m + 1, left.size(), str(left[idx_m].get("text"))]
			var hist: Array = state["history"]
			if hist.is_empty():
				paired_lbl.text = "已配对：（暂无）"
			else:
				var lines: Array[String] = []
				for h in hist:
					lines.append("✓ %s → %s" % [str(h["l"]), str(h["r"])])
				paired_lbl.text = "已配对：\n" + "\n".join(lines)
		update_match_ui.call()
		var right_btns: Array[Button] = []
		for r in right:
			var b := Button.new()
			b.text = str(r.get("text"))
			b.custom_minimum_size.y = 42
			b.pressed.connect(func(rt=str(r.get("text")), btn=b):
				var i := int(state["i"])
				if i >= left.size():
					return
				var lt := str(left[i].get("text"))
				state["map"][lt] = rt
				state["history"].append({"l": lt, "r": rt, "btn": btn})
				state["i"] = i + 1
				btn.disabled = true
				update_match_ui.call()
				if int(state["i"]) >= left.size():
					GameState.push_undo({"kind": "exam", "qid": qid, "prev_index": exam_index})
					exam_responses[qid] = state["map"].duplicate()
					exam_index += 1
					_show_exam()
			)
			box.add_child(b)
			right_btns.append(b)
		var m_ops := HBoxContainer.new()
		m_ops.add_theme_constant_override("separation", 10)
		box.add_child(m_ops)
		var undo_m := Button.new()
		undo_m.text = "← 撤回上一条"
		undo_m.pressed.connect(func():
			var hist: Array = state["history"]
			if hist.is_empty():
				return
			var last_h: Dictionary = hist.pop_back()
			state["map"].erase(str(last_h["l"]))
			state["i"] = maxi(0, int(state["i"]) - 1)
			var lb: Button = last_h["btn"]
			if is_instance_valid(lb):
				lb.disabled = false
			update_match_ui.call()
		)
		m_ops.add_child(undo_m)
		var reset_m := Button.new()
		reset_m.text = "重选本题"
		reset_m.pressed.connect(func():
			state["i"] = 0
			state["map"].clear()
			state["history"].clear()
			for rb in right_btns:
				rb.disabled = false
			update_match_ui.call()
		)
		m_ops.add_child(reset_m)
	elif q.get("type") == "python_fill":
		var code_card := PanelContainer.new()
		code_card.add_theme_stylebox_override("panel", UI.box(UI.FOREST, UI.TEAL, 10, Vector2(16, 12)))
		box.add_child(code_card)
		var tmpl := _panel_label(str(q.get("template", "")).replace("\\n", "\n"), 19)
		tmpl.add_theme_color_override("font_color", UI.GOLD)
		code_card.add_child(tmpl)
		var edit := LineEdit.new()
		edit.placeholder_text = "请输入动作指令（如 heat 或 加热），也可直接点下方选项填入"
		edit.custom_minimum_size.y = 42
		if answered:
			edit.text = str(exam_responses.get(qid))
		box.add_child(edit)
		var chip_row := HFlowContainer.new()
		chip_row.add_theme_constant_override("h_separation", 8)
		chip_row.add_theme_constant_override("v_separation", 6)
		box.add_child(chip_row)
		for word_item in _shuffle_choices([
			{"id": "heat", "text": "heat"},
			{"id": "stop", "text": "stop"},
			{"id": "cool", "text": "cool"},
			{"id": "wait", "text": "wait"},
		], "c04_words"):
			var w_btn := Button.new()
			var w_txt := str(word_item["text"])
			w_btn.text = w_txt
			w_btn.custom_minimum_size = Vector2(96, 38)
			w_btn.pressed.connect(func():
				edit.text = w_txt
			)
			chip_row.add_child(w_btn)
		var ok := Button.new()
		ok.text = "完成作答，去交卷 →" if exam_index + 1 >= exam_questions.size() else "下一题 →"
		ok.custom_minimum_size.y = 44
		UI.emphasize(ok)
		ok.pressed.connect(func():
			var val := edit.text.strip_edges()
			if val.is_empty():
				FX.shake(edit, 8.0)
				_toast("请先输入动作指令，或直接点上方快捷选项填入！")
				return
			GameState.push_undo({"kind": "exam", "qid": qid, "prev_index": exam_index})
			exam_responses[qid] = val
			exam_index += 1
			_show_exam()
		)
		box.add_child(ok)
		_set_focus(ok)
	else:
		var skip := Button.new()
		skip.text = "下一题"
		skip.pressed.connect(func():
			exam_index += 1
			_show_exam()
		)
		box.add_child(skip)
	var nav := HBoxContainer.new()
	box.add_child(nav)
	var prev := Button.new()
	prev.text = "上一题"
	prev.disabled = exam_index <= 0
	prev.pressed.connect(func():
		if exam_index > 0:
			exam_index -= 1
			_show_exam()
	)
	nav.add_child(prev)
	var tip2 := Label.new()
	tip2.text = "提交前不显示对错。"
	tip2.modulate = Color(0.45, 0.45, 0.45)
	nav.add_child(tip2)
	_nav_back(box)



func _show_exam_result() -> void:
	screen = "exam"
	_clear_stage()
	var art := _art("res://assets/locked/MB-01.png")
	art.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	art.modulate = Color("68756a")
	stage.add_child(art)
	var desk := PanelContainer.new()
	desk.add_theme_stylebox_override("panel", UI.box(UI.PAPER, UI.LINE, 16, Vector2(24, 16)))
	desk.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	desk.offset_left = 100
	desk.offset_right = -100
	desk.offset_top = 14
	desk.offset_bottom = -14
	stage.add_child(desk)
	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 10)
	desk.add_child(root_v)

	var res: Dictionary = GameState.last_exam_result
	var base_ok := int(res.get("baseCorrect", 0))
	var base_total := int(res.get("baseTotal", 16))
	var chal_ok := int(res.get("challengeCorrect", 0))
	var chal_total := int(res.get("challengeTotal", 4))
	var chal_done := bool(res.get("challengeAnswered", false))
	var passed := bool(res.get("knowledgePassed", false))
	var wrong_items: Array = res.get("wrongItems", [])

	var banner := PanelContainer.new()
	banner.add_theme_stylebox_override("panel", UI.box(
		Color("e3f3eb") if passed else Color("fff2dd"),
		Color("2c8769") if passed else Color("d9982c"),
		12, Vector2(18, 12)
	))
	root_v.add_child(banner)
	var b_col := VBoxContainer.new()
	b_col.add_theme_constant_override("separation", 4)
	banner.add_child(b_col)
	var score_line := "本次得分：基础层 %d ／ %d 题" % [base_ok, base_total]
	if chal_done:
		score_line += " ｜ 挑战层 %d ／ %d 题（加分）" % [chal_ok, chal_total]
	var head := _panel_label(score_line, 24)
	head.add_theme_color_override("font_color", Color("17573f") if passed else Color("8c4b0e"))
	b_col.add_child(head)
	var sub_msg := "恭喜达标！可以去试玩《纸船抢灯》，也可以继续挑战提升。" if passed else "本次暂未达标（需基础 ≥ 13／16 且各部分过半）。请先看看下面的错题答案与解析，再点「重新作答」试一次！"
	var sub := _panel_label(sub_msg, 17)
	b_col.add_child(sub)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root_v.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	scroll.add_child(list)

	if wrong_items.is_empty():
		var all_ok := _panel_label("太棒了！本次作答的题目全部答对，没有错题。", 19)
		all_ok.add_theme_color_override("font_color", Color("1f7556"))
		list.add_child(all_ok)
	else:
		var tip := _panel_label("错题答案与解析（共 %d 题）：" % wrong_items.size(), 18)
		tip.add_theme_color_override("font_color", UI.TEAL)
		list.add_child(tip)
		for item in wrong_items:
			var card := PanelContainer.new()
			card.add_theme_stylebox_override("panel", UI.box(Color.WHITE, UI.LINE, 10, Vector2(14, 10)))
			list.add_child(card)
			var c_col := VBoxContainer.new()
			c_col.add_theme_constant_override("separation", 4)
			card.add_child(c_col)
			var tag := "【未作答】" if bool(item.get("unanswered", false)) else "【答错了】"
			var q_title := _panel_label("%s %s %s" % [str(item.get("code", "")), tag, str(item.get("prompt", ""))], 17)
			c_col.add_child(q_title)
			var ans_lab := _panel_label("参考答案：" + str(item.get("correctAnswer", "")), 16)
			ans_lab.add_theme_color_override("font_color", Color("1c6852"))
			c_col.add_child(ans_lab)
			var exp_lab := _panel_label("解析：" + str(item.get("explain", "")), 15)
			exp_lab.add_theme_color_override("font_color", UI.MUTED)
			c_col.add_child(exp_lab)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	root_v.add_child(actions)
	var retry := Button.new()
	retry.text = "重新作答"
	retry.custom_minimum_size = Vector2(160, 44)
	retry.pressed.connect(func():
		exam_responses.clear()
		exam_include_challenge = false
		exam_index = 0
		ClassroomBridge.exam_paper(false)
	)
	actions.add_child(retry)
	if passed:
		var boat := Button.new()
		boat.text = "试玩《纸船抢灯》"
		boat.custom_minimum_size = Vector2(190, 44)
		boat.pressed.connect(_open_boat_preview)
		UI.emphasize(boat)
		actions.add_child(boat)
		_set_focus(boat)
		if not exam_include_challenge:
			var ch := Button.new()
			ch.text = "挑战提升（4题）"
			ch.custom_minimum_size = Vector2(160, 44)
			ch.pressed.connect(func():
				exam_include_challenge = true
				ClassroomBridge.exam_paper(true)
			)
			actions.add_child(ch)
	else:
		UI.emphasize(retry)
		_set_focus(retry)
	var back_map := Button.new()
	back_map.text = "返回校园地图"
	back_map.custom_minimum_size = Vector2(150, 44)
	back_map.pressed.connect(_show_map)
	actions.add_child(back_map)
	var toast_score := "已交卷：基础 %d／%d" % [base_ok, base_total]
	if chal_done:
		toast_score += " ｜ 挑战 %d／%d" % [chal_ok, chal_total]
	_toast(toast_score)
	if passed:
		FX.play_fanfare(self)
		var burst := FX.ConfettiLayer.new()
		stage.add_child(burst)
	else:
		FX.play_error_tone(self)
		FX.shake(banner, 9.0)


func _attach_exam_diagram(box: VBoxContainer, q: Dictionary) -> void:
	var ref := str(q.get("diagramRef", "")).strip_edges()
	if ref == "":
		return
	var kind := str(q.get("diagramKind", "microwave")).strip_edges()
	if kind != "" and kind != "microwave":
		var reject := Label.new()
		reject.text = "本题图须为微波炉过程。"
		reject.modulate = Color(0.55, 0.3, 0.1)
		box.add_child(reject)
		return
	var note := str(q.get("diagramNote", "")).strip_edges()
	var path := ""
	var fallback_cap := ""
	match ref:
		"S3-01":
			path = "res://assets/placeholders/S3-01-labeled.png"
			fallback_cap = "无反馈微波炉工作过程图（反例）"
		"S3-02":
			path = "res://assets/placeholders/S3-02.png"
			fallback_cap = "含反馈微波炉工作过程示意图"
		_:
			return
	var cap_text := note if note != "" else fallback_cap
	if ref == "S3-01" and ("含反馈图" in cap_text) and ("无反馈" not in cap_text):
		cap_text = fallback_cap
	var cap := Label.new()
	cap.text = cap_text
	cap.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cap.add_theme_color_override("font_color", UI.TEAL)
	box.add_child(cap)
	var mw := _tex(path)
	if mw:
		var frame := PanelContainer.new()
		frame.add_theme_stylebox_override("panel", UI.box(Color.WHITE, UI.LINE, 10, Vector2(8, 8)))
		box.add_child(frame)
		var tr := TextureRect.new()
		tr.texture = mw
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.custom_minimum_size = Vector2(680, 240)
		frame.add_child(tr)


func _miss_tip(station: String) -> String:
	var n := int(GameState.misses.get(station, 1))
	# 三错递进：方向 → 缩范围 → 二选一（不泄完整答案）
	match station:
		"station1":
			if n <= 1:
				return "先看：结果是从哪里知道的？"
			elif n == 2:
				return "对照「反馈」列和过程列。"
			else:
				return "二选一：观察液面，还是继续倒？"
		"station2":
			if n <= 1:
				return "先问：谁在看结果？"
			elif n == 2:
				return "线索：检查衣服、试探食物。"
			else:
				return "二选一：人获取，还是机器自检？"
		"station3":
			if n <= 1:
				return "缺了哪一步：检测还是回边？"
			elif n == 2:
				return "看食物温度侧和计算框。"
			else:
				return "二选一：先放检测，还是先改计算？"
		_:
			return "再看清题目在问什么。"


func _nav_back(box: VBoxContainer) -> void:
	var back := Button.new()
	back.text = "回地图"
	back.pressed.connect(_show_map)
	box.add_child(back)


func _set_focus(ctrl: Control) -> void:
	if is_instance_valid(focus_ring):
		focus_ring.hide()
		focus_ring.queue_free()
	focus_ring = _add_focus_marker(ctrl) if ctrl != null else null


func _add_focus_marker(ctrl: Control) -> ColorRect:
	# 贴在按钮内沿，随按钮滚动，也由滚动区裁切。
	var marker := ColorRect.new()
	marker.color = Color(1.0, 0.85, 0.15, 0.9)
	marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marker.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	marker.offset_left = 4
	marker.offset_right = -4
	marker.offset_top = -5
	marker.offset_bottom = -1
	ctrl.add_child(marker)
	return marker


func _tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path)
	return null


func _play_video_key(key: String) -> bool:
	if GameState.config.is_empty():
		_toast("配置未就绪，暂不能打开视频（不会提交）")
		return false
	var videos: Dictionary = GameState.config.get("videos", {})
	if videos.is_empty():
		_toast("视频表为空，暂不能打开（不会提交）")
		return false
	var rel := str(videos.get(key, ""))
	if rel == "":
		_toast("视频键 %s 路径为空（不会提交）" % key)
		return false
	# Win7／Web：mp4 走同源 HTML5 点播（可暂停），不打进 pck 以控包体
	var url := "/assets/" + rel
	if OS.has_feature("web") and JavaScriptBridge.has_method("eval"):
		var js := """
		(function(){
		  var old=document.getElementById('g6l11-video-overlay');
		  if(old) old.remove();
		  var wrap=document.createElement('div');
		  wrap.id='g6l11-video-overlay';
		  wrap.setAttribute('role','dialog'); wrap.setAttribute('aria-modal','true'); wrap.setAttribute('aria-label','课堂视频');
		  wrap.style.cssText='position:fixed;top:0;right:0;bottom:0;left:0;background:rgba(0,0,0,.55);z-index:9999;display:flex;align-items:center;justify-content:center;';
		  var box=document.createElement('div');
		  box.style.cssText='background:#111;padding:12px;border-radius:12px;max-width:90vw;';
		  var v=document.createElement('video');
		  v.src='%s'; v.controls=true; v.style.cssText='width:86vw;max-width:880px;height:auto;background:#000';
		  var close=document.createElement('button');
		  close.textContent='关闭'; close.style.cssText='display:block;margin:8px auto 0;padding:8px 16px;';
		  function dismiss(){ v.pause(); wrap.remove(); var canvas=document.getElementById('canvas'); if(canvas) canvas.focus(); }
		  close.onclick=dismiss;
		  wrap.addEventListener('keydown',function(event){ if(event.key==='Escape'){ event.preventDefault(); event.stopPropagation(); dismiss(); } });
		  box.appendChild(v); box.appendChild(close); wrap.appendChild(box);
		  document.body.appendChild(wrap);
		  close.focus();
		  // 点播才播：创建后不自动 play，等用户点 controls 的播放
		})();
		""" % url
		JavaScriptBridge.eval(js, true)
		var page := JavaScriptBridge.get_interface("document")
		var opened: bool = page != null and page.getElementById("g6l11-video-overlay") != null
		_toast("视频已打开，可播放或暂停。" if opened else "视频窗口没有打开，请再试一次。")
		return opened
	var res_path := "res://assets/" + rel
	if ResourceLoader.exists(res_path):
		video_player.stream = load(res_path)
		video_panel.visible = true
		# 不自动播：仅显示面板，等用户点播放／暂停
		_toast("点「播放／暂停」开始（默认可暂停）")
		return true
	_toast("视频请用 Web 导出后同源点播：" + url)
	return false


func _toggle_video() -> void:
	if video_player.is_playing():
		video_player.paused = not video_player.paused
	else:
		video_player.play()


func _unhandled_input(event: InputEvent) -> void:
	if learn_mask != null:
		if event.is_action_pressed("ui_cancel") and not _learn_first:
			_close_learn()
		return
	if replay_mask != null:
		if event.is_action_pressed("ui_cancel"):
			_close_story_replay()
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("undo_step"):
		_undo()
	if event.is_action_pressed("ui_cancel") and video_panel.visible:
		video_player.stop()
		video_panel.visible = false
