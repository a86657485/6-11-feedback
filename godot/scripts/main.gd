extends Control

## 六年级第11课学生端主界面骨架。未走查、未经独立审查，不得称课堂可用。
## Win7：少粒子/少模糊；视频点播可暂停；CHAR-player 按帧裁切，不整表当场景。

const CLASSES := ["601", "602", "603", "604", "605", "606"]
const STATIONS := ["station1", "station2", "station3"]

var root: Control
var hud: HBoxContainer
var stage: Control
var toast: Label
var focus_ring: ColorRect
var hint_btn: Button
var undo_btn: Button
var replay_btn: Button
var reset_btn: Button

var screen: String = "login"
var roster_cache: Dictionary = {}
var roster_class_cached: String = ""
var _login_list: ItemList
var _login_filtered: Array = []
var selected_class: String = "601"
var selected_student: String = ""
var intro_page: int = 0
var learn_open: bool = false
var story_seen: Dictionary = {}
var video_player: VideoStreamPlayer
var video_panel: PanelContainer

# S1 local
var s1_table: Dictionary = {}
var s1_campus_id: String = ""
var s1_campus_proc: String = ""
var s1_campus_fb: String = ""
var s1_learn_done: bool = false

# S2 local
var s2_q1 := ""
var s2_q2 := ""
var s2_q3 := ""
var s2_q4d := ""
var s2_q4i := ""
var s2_learn_done: bool = false
var s2_observe_played: bool = false

# S3 local
var s3_input := ""
var s3_output := ""
var s3_detect: bool = false
var s3_edge: bool = false
var s3_compute := ""
var s3_replaced: bool = false
var s3_two: Array = []
var s3_learn_done: bool = false
var s3_submitted_once: bool = false
var s3_sim_played: bool = false
var s3_edge_played: bool = false
var s3_setpoint: int = 60
var s3_step: int = 0  # 0输入 1输出 2检测 3回边 4计算 5交初稿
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
		theme = th
	_build_shell()
	GameState.state_changed.connect(_on_state)
	GameState.hint_changed.connect(_refresh_hud)
	ClassroomBridge.request_failed.connect(func(m): _toast(str(m)))
	ClassroomBridge.fetch_config()
	_show_login()


func _build_shell() -> void:
	root = self
	var bg := ColorRect.new()
	bg.color = Color(0.85, 0.92, 0.90)
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(bg)

	hud = HBoxContainer.new()
	hud.set_anchors_preset(PRESET_TOP_WIDE)
	hud.offset_bottom = 48
	hud.add_theme_constant_override("separation", 8)
	add_child(hud)

	var title := Label.new()
	title.text = "通过反馈知效果"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud.add_child(title)

	undo_btn = Button.new()
	undo_btn.text = "⌫ 撤回上一步"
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

	reset_btn = Button.new()
	reset_btn.text = "重做本关"
	reset_btn.pressed.connect(_reset_current)
	hud.add_child(reset_btn)

	stage = Control.new()
	stage.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	stage.offset_top = 52
	add_child(stage)

	focus_ring = ColorRect.new()
	focus_ring.color = Color(1, 0.85, 0.2, 0.35)
	focus_ring.visible = false
	focus_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(focus_ring)

	toast = Label.new()
	toast.set_anchors_preset(PRESET_BOTTOM_WIDE)
	toast.offset_top = -36
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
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
		c.queue_free()
	focus_ring.visible = false


func _toast(msg: String) -> void:
	toast.text = msg
	_idle_sec = 0.0


func _process(delta: float) -> void:
	# 约20秒停顿：加强当前导航提示，不泄答案
	if screen in ["login", ""]:
		return
	_idle_sec += delta
	if _idle_sec >= 20.0:
		_idle_sec = 0.0
		_nav_nudge()


func _nav_nudge() -> void:
	match screen:
		"station1":
			_toast("选：你是怎么知道结果的。")
		"station2":
			_toast("先分清：谁在看效果。")
		"station3":
			_toast(_s3_step_tip())
		"intro":
			_toast("一页一问，点下一页继续。")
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
	var item := GameState.pop_undo()
	if item.is_empty():
		_toast("没有可撤回的步骤")
		return
	match str(item.get("kind", "")):
		"s1_table":
			s1_table.erase(str(item.get("row")))
			_show_s1()
		"s2_q":
			set(str(item.get("field")), "")
			_show_s2()
		"s3_field":
			set(str(item.get("field")), item.get("prev"))
			_show_s3()
		"exam":
			var qid := str(item.get("qid"))
			exam_responses.erase(qid)
			exam_index = int(item.get("prev_index", exam_index))
			_toast("已撤回本题")
			_show_exam()
		_:
			_toast("已撤回")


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
		if screen == "station1":
			s1_table.clear(); s1_campus_id = ""; s1_campus_proc = ""; s1_campus_fb = ""; s1_learn_done = false; s1_step = 0
		elif screen == "station2":
			s2_q1 = ""; s2_q2 = ""; s2_q3 = ""; s2_q4d = ""; s2_q4i = ""; s2_learn_done = false; s2_step = 0; s2_observe_played = false
		elif screen == "station3":
			s3_input = ""; s3_output = ""; s3_detect = false; s3_edge = false; s3_compute = ""; s3_replaced = false; s3_two.clear(); s3_learn_done = false; s3_submitted_once = false; s3_step = 0
		ClassroomBridge.reset_station(screen)
		_toast("本关已清空，可重做")
		_open_station(screen)
		dlg.queue_free()
	)
	dlg.canceled.connect(func(): dlg.queue_free())
	dlg.popup_centered()


func _replay_story() -> void:
	# 二刷：首帧起可关，不必逐句看完
	var beats := [
		"闹钟响了，人却不一定起床？",
		"妈妈怎样一直叫到人起床？",
		"本课去哪玩：日常／值日室／微波炉图",
		"先搞清：机器为啥不知道好不好",
	]
	var mask := _make_dim_mask()
	stage.add_child(mask)
	var p := PanelContainer.new()
	p.name = "Replay"
	_center_fixed(p, 560, 300)
	stage.add_child(p)
	var v := VBoxContainer.new()
	p.add_child(v)
	var top := HBoxContainer.new()
	v.add_child(top)
	var title := Label.new()
	title.text = "剧情回放"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	var close := Button.new()
	close.text = "× 关闭"
	close.pressed.connect(func():
		mask.queue_free()
		p.queue_free()
	)
	top.add_child(close)
	var tip := Label.new()
	tip.text = "可随时关，不必看完。"
	tip.modulate = Color(0.4, 0.45, 0.42)
	v.add_child(tip)
	var body := Label.new()
	body.text = beats[0]
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(body)
	var state := {"i": 0}
	var next := Button.new()
	next.text = "下一段"
	next.pressed.connect(func():
		state["i"] = int(state["i"]) + 1
		if int(state["i"]) >= beats.size():
			mask.queue_free()
			p.queue_free()
			return
		body.text = str(beats[int(state["i"])])
	)
	v.add_child(next)
	_set_focus(close)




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
	# 1280×720：整页可滚动，保证「进入课堂」与「名单外」不被裁切
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	scroll.offset_left = 40
	scroll.offset_right = -40
	scroll.offset_top = 24
	scroll.offset_bottom = -24
	stage.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.custom_minimum_size = Vector2(560, 0)
	box.add_theme_constant_override("separation", 6)
	scroll.add_child(box)
	var h := Label.new()
	h.text = "选班级，再选姓名登录"
	h.add_theme_font_size_override("font_size", 22)
	box.add_child(h)
	var warn := Label.new()
	warn.text = "尚未可上课。这里没有教师大屏入口。"
	warn.modulate = Color(0.55, 0.35, 0.1)
	box.add_child(warn)
	var class_row := HBoxContainer.new()
	class_row.add_theme_constant_override("separation", 6)
	box.add_child(class_row)
	for cid in CLASSES:
		var b := Button.new()
		b.text = cid
		b.toggle_mode = true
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
	# 收紧名单高度，为底部按钮留空
	list.custom_minimum_size = Vector2(520, 160)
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
		ClassroomBridge.login(selected_class, selected_student)
		await GameState.state_changed
		if GameState.intro_seen:
			_show_map()
		else:
			_show_intro()
	)
	btn_row.add_child(go)
	var guest := Button.new()
	guest.text = "名单外姓名（测试）"
	guest.custom_minimum_size = Vector2(200, 40)
	guest.pressed.connect(func():
		ClassroomBridge.login(selected_class, "", "测试生", true)
		await GameState.state_changed
		_show_intro()
	)
	btn_row.add_child(guest)
	_set_focus(go)


func _show_intro() -> void:
	screen = "intro"
	_clear_stage()
	var pages := [
		{"q": "闹钟响了，人却不一定起床？", "img": "res://assets/locked/I-01.png", "vid": "H"},
		{"q": "妈妈怎样一直叫到人起床？", "img": "res://assets/locked/I-02.png", "vid": "H"},
		{"q": "本课去哪玩？", "cards": ["日常事件里的反馈", "人替设备看效果", "给微波炉补检测和回边"], "vid": "I"},
		{"q": "接受委托：先搞清机器为啥不知道好不好", "img": "res://assets/placeholders/BG-S1.png"},
	]
	if intro_page >= pages.size():
		ClassroomBridge.mark_intro()
		_show_map()
		return
	var page: Dictionary = pages[intro_page]
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	box.offset_left = 40
	box.offset_right = -40
	box.offset_top = 20
	box.offset_bottom = -20
	stage.add_child(box)
	var q := Label.new()
	q.text = str(page.get("q"))
	q.add_theme_font_size_override("font_size", 28)
	box.add_child(q)
	if page.has("img"):
		var tex := _tex(str(page["img"]))
		if tex:
			var tr := TextureRect.new()
			tr.texture = tex
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.custom_minimum_size = Vector2(900, 360)
			box.add_child(tr)
	if page.has("cards"):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		box.add_child(row)
		for c in page["cards"]:
			var card := PanelContainer.new()
			card.custom_minimum_size = Vector2(220, 120)
			var l := Label.new()
			l.text = str(c)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			card.add_child(l)
			row.add_child(card)
	var row2 := HBoxContainer.new()
	box.add_child(row2)
	if page.has("vid"):
		var vb := Button.new()
		vb.text = "点播放视频（默认可暂停）"
		vb.pressed.connect(func(): _play_video_key(str(page["vid"])))
		row2.add_child(vb)
	var skip := Button.new()
	skip.text = "跳过导入"
	skip.pressed.connect(func():
		intro_page = pages.size()
		ClassroomBridge.mark_intro()
		_show_map()
	)
	row2.add_child(skip)
	var next := Button.new()
	next.text = "下一页" if intro_page < pages.size() - 1 else "去直饮台／休息座"
	next.pressed.connect(func():
		intro_page += 1
		_show_intro()
	)
	row2.add_child(next)
	_set_focus(next)


func _show_map() -> void:
	screen = "map"
	_clear_stage()
	# 全幅可滚动，保证 1280×720 内 S1–S3／考核／奖励都看得见、点得到
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	stage.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.custom_minimum_size = Vector2(680, 0)
	box.add_theme_constant_override("separation", 8)
	scroll.add_child(box)
	var h := Label.new()
	h.text = "%s｜刚好能用升级行动" % GameState.display_name
	box.add_child(h)
	var mb := _tex("res://assets/locked/MB-01.png")
	if mb:
		var tr := TextureRect.new()
		tr.texture = mb
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.custom_minimum_size = Vector2(640, 120)
		box.add_child(tr)
	var tip := Label.new()
	tip.text = _map_branch_tip()
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(tip)
	_add_station_btn(box, "station1", "S1 日常事件反馈", true)
	var s1ok := GameState.station_verified("station1")
	_add_station_btn(box, "station2", "S2 人替设备看效果", s1ok)
	var s2ok := GameState.station_verified("station2")
	_add_station_btn(box, "station3", "S3 微波炉含反馈图", s2ok)
	var exam_btn := Button.new()
	if GameState.exam_unlocked:
		exam_btn.text = "去考核席"
	else:
		exam_btn.text = "考核席（三站核验后开考）"
	exam_btn.disabled = not GameState.exam_unlocked
	exam_btn.pressed.connect(func():
		exam_include_challenge = false
		ClassroomBridge.exam_paper(false)
	)
	box.add_child(exam_btn)
	if GameState.exam_unlocked:
		_set_focus(exam_btn)
	var redeem := Button.new()
	redeem.text = "奖励待确认（兑换关闭）"
	redeem.pressed.connect(func():
		ClassroomBridge.redeem("shell-pending")
		_toast("兑换关闭。待确认检测—比较—回边壳。")
		if OS.has_feature("web") and JavaScriptBridge.has_method("eval"):
			JavaScriptBridge.eval("window.location.href='/reward-pending';", true)
	)
	box.add_child(redeem)


func _map_branch_tip() -> String:
	# 解锁核验态分支：已完成前置未核验 → 不指重做前置
	for sid in STATIONS:
		if GameState.station_passed(sid) and not GameState.station_verified(sid):
			return "这一站做完了，去提交／核验就好。"
	if not GameState.station_verified("station1"):
		return "先去直饮台，从表里找「看结果」。"
	if not GameState.station_verified("station2"):
		return "可以去值日室了。"
	if not GameState.station_verified("station3"):
		return "可以去作图板了。"
	if GameState.exam_unlocked:
		return "三处查完，来答题。"
	return "上一站核验后，才能进下一站。"


func _add_station_btn(box: VBoxContainer, id: String, label: String, unlocked: bool) -> void:
	var b := Button.new()
	var status := ""
	var branch := "unlocked"
	if GameState.station_passed(id) and GameState.station_verified(id):
		status = "（已完成）"
	elif GameState.station_passed(id) and not GameState.station_verified(id):
		status = "（待核验，不必重做）"
		branch = "done_unverified"
	elif not unlocked:
		status = "（先完成上一处）"
		branch = "locked"
	b.text = label + status
	b.disabled = false  # 允许点锁定钮，只给分支话术，不进站
	b.pressed.connect(func():
		if branch == "locked":
			_toast("先把上一处核验完成，再来这里。")
			return
		if branch == "done_unverified":
			_toast("已做完，去提交／核验就好。")
		_open_station(id)
	)
	box.add_child(b)
	if unlocked and not GameState.station_verified(id):
		_set_focus(b)


func _open_station(id: String) -> void:
	screen = id
	match id:
		"station1":
			_show_s1()
		"station2":
			_show_s2()
		"station3":
			_show_s3()


func _three_q(station: String) -> VBoxContainer:
	# 进站三问：每次 1～2 句短对白，单句≤25字（由配置保证）
	var cfg: Dictionary = GameState.config.get("stations", {})
	var tq: Dictionary = cfg.get("threeQuestions", {}).get(station, {})
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	var who := "陈老师" if station == "station1" else "小安"
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	# 陈老师：只用五向表裁出的正面立绘，禁止整表硬贴
	if station == "station1":
		var face := _tex("res://assets/placeholders/CHAR-drink-front.png")
		if face:
			var tr := TextureRect.new()
			tr.texture = face
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.custom_minimum_size = Vector2(96, 220)
			row.add_child(tr)
	var bubble := PanelContainer.new()
	bubble.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var inner := VBoxContainer.new()
	bubble.add_child(inner)
	var name_l := Label.new()
	name_l.text = who + "："
	name_l.modulate = Color(0.15, 0.45, 0.42)
	inner.add_child(name_l)
	for k in ["what", "who"]:
		var l := Label.new()
		l.text = str(tq.get(k, ""))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		inner.add_child(l)
	row.add_child(bubble)
	var check := Label.new()
	check.text = "做完要能验证：" + str(tq.get("check", "")).replace("做完能验证：", "").replace("做完能看出：", "").replace("做完能判断：", "")
	check.modulate = Color(0.25, 0.35, 0.3)
	check.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(check)
	return box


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
	# 盖在 stage 上的居中叠加层（半透明遮罩）；勿跟在滚动内容后错位
	var mask := _make_dim_mask()
	stage.add_child(mask)
	# 1280×720 扣除 HUD≈52 后约 668 高；面板固定高度，顶／底栏常显
	var panel_w := 720.0
	var panel_h := 560.0
	var p := PanelContainer.new()
	p.name = "LearnCard"
	_center_fixed(p, panel_w, panel_h)
	stage.add_child(p)
	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 6)
	p.add_child(root_v)
	# 顶栏固定：标题 + × 关闭（首次 disabled，回看可关）
	var top := HBoxContainer.new()
	root_v.add_child(top)
	var title := Label.new()
	title.text = str(cfg.get("title", "先看一看"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	var close := Button.new()
	close.text = "× 关闭"
	close.custom_minimum_size = Vector2(96, 40)
	# 首次：须点「开始探究」；回看：首帧起可关（Esc／× 不可跳过未看过的先学）
	close.disabled = not already
	top.add_child(close)
	var tip := Label.new()
	tip.text = "回看可随时关。" if already else "先看懂再动手。"
	tip.modulate = Color(0.35, 0.45, 0.4)
	root_v.add_child(tip)
	# 中部可滚：教材图 + 文案；图高收敛
	var mid := ScrollContainer.new()
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid.custom_minimum_size = Vector2(0, 320)
	root_v.add_child(mid)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 6)
	mid.add_child(body)
	var asset := str(cfg.get("asset", ""))
	if asset != "":
		var tex := _tex("res://assets/" + asset)
		if tex:
			var tr := TextureRect.new()
			tr.texture = tex
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.custom_minimum_size = Vector2(640, 160)
			body.add_child(tr)
	for line in cfg.get("lines", []):
		var l := Label.new()
		l.text = str(line)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(640, 0)
		body.add_child(l)
	# 底栏固定：「开始探究」
	var start := Button.new()
	start.text = "开始探究"
	start.custom_minimum_size = Vector2(0, 44)
	root_v.add_child(start)
	var dismiss := func():
		mask.queue_free()
		p.queue_free()
	close.pressed.connect(func():
		dismiss.call()
	)
	start.pressed.connect(func():
		dismiss.call()
		on_done.call()
	)
	_set_focus(start if not already else close)


# ---------- S1 ----------
func _show_s1() -> void:
	screen = "station1"
	_clear_stage()
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	stage.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.custom_minimum_size = Vector2(1200, 0)
	box.add_theme_constant_override("separation", 8)
	scroll.add_child(box)
	box.add_child(_three_q("station1"))
	var task1 := Label.new()
	task1.text = "选：你是怎么知道结果的。"
	task1.add_theme_font_size_override("font_size", 20)
	box.add_child(task1)
	if not s1_learn_done:
		var learn := Button.new()
		learn.text = "打开先学卡"
		learn.pressed.connect(func():
			_show_learn("station1", func():
				s1_learn_done = true
				_show_s1()
			)
		)
		box.add_child(learn)
		_set_focus(learn)
		_nav_back(box)
		return
	var review1 := Button.new()
	review1.text = "回看先学卡"
	review1.pressed.connect(func():
		_show_learn("station1", func():
			pass
		)
	)
	box.add_child(review1)
	var cfg = GameState.config.get("stations", {}).get("s1", {})
	var table: Array = cfg.get("table", [])
	var opts: Array = cfg.get("feedbackOptions", [])
	for row in table:
		var rid := str(row.get("id"))
		var line := HBoxContainer.new()
		box.add_child(line)
		var lab := Label.new()
		lab.text = "%s｜%s｜反馈：" % [row.get("event"), row.get("process")]
		lab.custom_minimum_size = Vector2(520, 0)
		line.add_child(lab)
		var opt := OptionButton.new()
		opt.add_item("（请选择）", 0)
		var i := 1
		for o in opts:
			opt.add_item(str(o.get("text")), i)
			opt.set_item_metadata(i, str(o.get("id")))
			i += 1
		if s1_table.has(rid):
			for j in range(opt.item_count):
				if str(opt.get_item_metadata(j)) == str(s1_table[rid]):
					opt.select(j)
		opt.item_selected.connect(func(idx, r=rid, ob=opt):
			if idx <= 0:
				return
			GameState.push_undo({"kind": "s1_table", "row": r})
			s1_table[r] = str(ob.get_item_metadata(idx))
		)
		line.add_child(opt)
	# campus
	var camp := Label.new()
	camp.text = "再选一件校园里的事（非教材三例改名）"
	box.add_child(camp)
	var campus_events: Array = cfg.get("campusEvents", [])
	var crow := HBoxContainer.new()
	box.add_child(crow)
	for ev in campus_events:
		var b := Button.new()
		b.text = str(ev.get("event"))
		b.pressed.connect(func(eid=str(ev.get("id"))):
			s1_campus_id = eid
			_toast("已选校园事件")
		)
		crow.add_child(b)
	var prow := HBoxContainer.new()
	box.add_child(prow)
	for o in cfg.get("campusProcess", []):
		var b := Button.new()
		b.text = "过程：" + str(o.get("text"))
		b.pressed.connect(func(oid=str(o.get("id"))): s1_campus_proc = oid)
		prow.add_child(b)
	var frow := HBoxContainer.new()
	box.add_child(frow)
	for o in cfg.get("campusFeedback", []):
		var b := Button.new()
		b.text = "反馈：" + str(o.get("text"))
		b.pressed.connect(func(oid=str(o.get("id"))): s1_campus_fb = oid)
		frow.add_child(b)
	var submit := Button.new()
	submit.text = "提交本站"
	submit.pressed.connect(func():
		var payload := {
			"learnDone": s1_learn_done,
			"tableAnswers": s1_table,
			"campusEventId": s1_campus_id,
			"campusProcessId": s1_campus_proc,
			"campusFeedbackId": s1_campus_fb,
		}
		ClassroomBridge.report_station("station1", payload)
		await GameState.state_changed
		if GameState.station_verified("station1"):
			_toast("S1 已核验，可去值日室")
			_show_map()
		else:
			GameState.misses["station1"] = int(GameState.misses.get("station1", 0)) + 1
			_toast(_miss_tip("station1"))
	)
	box.add_child(submit)
	_set_focus(submit)
	_nav_back(box)


# ---------- S2 ----------
func _show_s2() -> void:
	screen = "station2"
	_clear_stage()
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	stage.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.custom_minimum_size = Vector2(1200, 0)
	box.add_theme_constant_override("separation", 8)
	scroll.add_child(box)
	box.add_child(_three_q("station2"))
	var task2 := Label.new()
	task2.text = "分清：谁在看效果。"
	task2.add_theme_font_size_override("font_size", 20)
	box.add_child(task2)
	var bg := _tex("res://assets/placeholders/S2-01.png")
	if bg:
		var tr := TextureRect.new()
		tr.texture = bg
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.custom_minimum_size = Vector2(640, 180)
		box.add_child(tr)
	if not s2_learn_done:
		var learn := Button.new()
		learn.text = "打开先学卡"
		learn.pressed.connect(func():
			_show_learn("station2", func():
				s2_learn_done = true
				_show_s2()
			)
		)
		box.add_child(learn)
		_set_focus(learn)
		_nav_back(box)
		return
	var review2 := Button.new()
	review2.text = "回看先学卡"
	review2.pressed.connect(func():
		_show_learn("station2", func():
			pass
		)
	)
	box.add_child(review2)
	var opts: Dictionary = GameState.config.get("stations", {}).get("s2", {}).get("options", {})
	_add_choice_row(box, "Q1 爸爸怎样知道衣服没洗干净？", opts.get("q1", []), "s2_q1")
	_add_choice_row(box, "Q2 小智怎样知道食物没热透？", opts.get("q2", []), "s2_q2")
	_add_choice_row(box, "Q3 这两台要不要靠人获取反馈？", opts.get("q3", []), "s2_q3")
	var obs := Button.new()
	obs.text = "看一看（点播对照，播完≠过关）"
	obs.pressed.connect(func():
		s2_observe_played = true
		_play_video_key("J")
	)
	box.add_child(obs)
	_add_choice_row(box, "Q4 若自己会看，加什么检测？", opts.get("q4_device", []), "s2_q4d")
	_add_choice_row(box, "Q4 得到什么信息？", opts.get("q4_info", []), "s2_q4i")
	var submit := Button.new()
	submit.text = "提交本站（不作图完结）"
	submit.pressed.connect(func():
		var payload := {
			"learnDone": s2_learn_done,
			"q1": s2_q1,
			"q2": s2_q2,
			"q3": s2_q3,
			"q4Device": s2_q4d,
			"q4Info": s2_q4i,
			"observePlayed": s2_observe_played,
		}
		ClassroomBridge.report_station("station2", payload)
		await GameState.state_changed
		if GameState.station_verified("station2"):
			_toast("S2 已核验，可去作图板")
			_show_map()
		else:
			GameState.misses["station2"] = int(GameState.misses.get("station2", 0)) + 1
			_toast(_miss_tip("station2"))
	)
	box.add_child(submit)
	_set_focus(submit)
	_nav_back(box)


func _add_choice_row(box: VBoxContainer, title: String, options: Array, field: String) -> void:
	var lab := Label.new()
	lab.text = title
	box.add_child(lab)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	var current := str(get(field))
	for o in options:
		var b := Button.new()
		var oid := str(o.get("id"))
		b.text = str(o.get("text"))
		# 未作答零高亮；仅已选项弱回显
		if current != "" and oid == current:
			b.text = "✓ " + b.text
			b.modulate = Color(0.85, 1.0, 0.9)
		b.pressed.connect(func(sel=oid, f=field):
			GameState.push_undo({"kind": "s2_q", "field": f})
			set(f, sel)
			_toast("已选择")
			_show_s2()
		)
		row.add_child(b)


# ---------- S3 ----------
func _show_s3() -> void:
	screen = "station3"
	_clear_stage()
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	stage.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.custom_minimum_size = Vector2(1240, 0)
	scroll.add_child(box)
	box.add_theme_constant_override("separation", 8)
	box.add_child(_three_q("station3"))

	var note := Label.new()
	note.text = "就画这张微波炉图。别改成直饮水。"
	note.modulate = Color(0.55, 0.3, 0.1)
	box.add_child(note)

	# 底图：S3-01 无反馈微波炉（保持比例）。禁止当 K 回边底。
	var board := PanelContainer.new()
	board.custom_minimum_size = Vector2(1180, 300)
	box.add_child(board)
	var board_v := VBoxContainer.new()
	board.add_child(board_v)
	var tex := _tex("res://assets/locked/S3-01.png")
	if tex:
		var tr := TextureRect.new()
		tr.texture = tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.custom_minimum_size = Vector2(1100, 220)
		board_v.add_child(tr)
	var cap := Label.new()
	cap.text = "底＝S3-01 无反馈图。K／L 另点播，不共用。"
	cap.modulate = Color(0.4, 0.4, 0.4)
	board_v.add_child(cap)

	# 玩家一帧（四向表裁切）
	var player := _tex("res://assets/locked/CHAR-player.png")
	if player:
		var atlas := AtlasTexture.new()
		atlas.atlas = player
		var w := player.get_width()
		var h := player.get_height()
		atlas.region = Rect2(0, 0, max(1, int(w / 4.0)), max(1, int(h / 4.0)) if h >= w else h)
		var face := TextureRect.new()
		face.texture = atlas
		face.custom_minimum_size = Vector2(48, 48)
		face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		box.add_child(face)

	if not s3_learn_done:
		var learn := Button.new()
		learn.text = "打开先学卡"
		learn.pressed.connect(func():
			_show_learn("station3", func():
				s3_learn_done = true
				s3_step = 0
				_show_s3()
			)
		)
		box.add_child(learn)
		_set_focus(learn)
		_nav_back(box)
		return
	var review3 := Button.new()
	review3.text = "回看先学卡"
	review3.pressed.connect(func():
		_show_learn("station3", func():
			pass
		)
	)
	box.add_child(review3)

	# —— 可视作图画布：输入→计算→输出＋检测＋回边 ——
	box.add_child(_s3_diagram_panel())
	var step_tip := Label.new()
	step_tip.text = _s3_step_tip()
	step_tip.add_theme_font_size_override("font_size", 20)
	box.add_child(step_tip)

	var cfg: Dictionary = GameState.config.get("stations", {}).get("s3", {})
	match s3_step:
		0:
			_s3_option_row(box, "补输入（希望达到的温度）", cfg.get("inputOptions", []), "input")
			var next0 := Button.new()
			next0.text = "下一步：补输出"
			next0.disabled = s3_input == ""
			next0.pressed.connect(func():
				s3_step = 1
				_show_s3()
			)
			box.add_child(next0)
			_set_focus(next0 if s3_input != "" else null)
		1:
			_s3_option_row(box, "补输出（加热效果）", cfg.get("outputOptions", []), "output")
			var next1 := Button.new()
			next1.text = "下一步：放检测"
			next1.disabled = s3_output == ""
			next1.pressed.connect(func():
				s3_step = 2
				_show_s3()
			)
			box.add_child(next1)
			_set_focus(next1 if s3_output != "" else null)
		2:
			var det := Button.new()
			det.text = "从食物温度这边加上「检测」"
			det.pressed.connect(func():
				GameState.push_undo({"kind": "s3_field", "field": "s3_detect", "prev": s3_detect})
				s3_detect = true
				s3_step = 3
				_show_s3()
			)
			box.add_child(det)
			_set_focus(det)
		3:
			var edge := Button.new()
			edge.text = "拉回边：检测结果送回比较"
			edge.pressed.connect(func():
				GameState.push_undo({"kind": "s3_field", "field": "s3_edge", "prev": s3_edge})
				s3_edge = true
				s3_step = 4
				_show_s3()
			)
			box.add_child(edge)
			_set_focus(edge)
		4:
			_s3_option_row(box, "改计算（点选句块）", cfg.get("computeOptions", []), "compute")
			var warn := Label.new()
			warn.text = "期望值还要留着，别删掉。"
			warn.modulate = Color(0.55, 0.3, 0.1)
			box.add_child(warn)
			var next4 := Button.new()
			next4.text = "下一步：交初稿"
			next4.disabled = s3_compute == ""
			next4.pressed.connect(func():
				s3_step = 5
				_show_s3()
			)
			box.add_child(next4)
			_set_focus(next4 if s3_compute != "" else null)
		_:
			var submit := Button.new()
			submit.text = "提交初稿（先交再对照）"
			submit.pressed.connect(_submit_s3_draft)
			box.add_child(submit)
			_set_focus(submit)

	if s3_submitted_once:
		var sep := HSeparator.new()
		box.add_child(sep)
		var after := Label.new()
		after.text = "初稿已交。可对照，也可改完再核验。"
		box.add_child(after)
		var kl := Label.new()
		kl.text = "K＝回边说明；L＝运行示意。不共用底。"
		kl.modulate = Color(0.35, 0.4, 0.45)
		box.add_child(kl)
		var edge_v := Button.new()
		edge_v.text = "点播回边说明（K）"
		edge_v.pressed.connect(func():
			s3_edge_played = true
			_play_video_key("K")
		)
		box.add_child(edge_v)
		var ph := _tex("res://assets/placeholders/S3-02.png")
		if ph:
			var tr2 := TextureRect.new()
			tr2.texture = ph
			tr2.custom_minimum_size = Vector2(520, 150)
			tr2.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr2.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			box.add_child(tr2)
			var phcap := Label.new()
			phcap.text = "S3-02 占位；非 S3-01，不当 L 底。"
			phcap.modulate = Color(0.45, 0.45, 0.45)
			box.add_child(phcap)
		var bound := Label.new()
		bound.text = "科学边界：有反馈≠一次永远完美。不说「闭环」。"
		bound.modulate = Color(0.45, 0.25, 0.1)
		box.add_child(bound)
		var e6 := Label.new()
		e6.text = "比无反馈时，多了哪两个过程？"
		box.add_child(e6)
		for o in cfg.get("twoProcessOptions", []):
			var cb := CheckBox.new()
			cb.text = str(o.get("text"))
			# 深色标签：浅底上清晰可读（不改选项字面）
			var ink := Color(0.10, 0.12, 0.14)
			cb.add_theme_color_override("font_color", ink)
			cb.add_theme_color_override("font_pressed_color", ink)
			cb.add_theme_color_override("font_hover_color", ink)
			cb.add_theme_color_override("font_hover_pressed_color", ink)
			cb.add_theme_color_override("font_focus_color", ink)
			cb.button_pressed = str(o.get("id")) in s3_two
			cb.toggled.connect(func(on, oid=str(o.get("id"))):
				if on and oid not in s3_two:
					s3_two.append(oid)
				elif (not on) and oid in s3_two:
					s3_two.erase(oid)
			)
			box.add_child(cb)
		# 布置 vs 运行分离
		var arrange := Label.new()
		arrange.text = "①布置期望温度（只改设定，不生成记录）"
		box.add_child(arrange)
		var sim_row := HBoxContainer.new()
		box.add_child(sim_row)
		var lab_sp := Label.new()
		lab_sp.text = "期望 %d℃" % s3_setpoint
		sim_row.add_child(lab_sp)
		var slider := HSlider.new()
		slider.min_value = 40
		slider.max_value = 90
		slider.value = s3_setpoint
		slider.custom_minimum_size = Vector2(220, 24)
		slider.value_changed.connect(func(v, lab=lab_sp):
			s3_setpoint = int(v)
			lab.text = "期望 %d℃" % s3_setpoint
		)
		sim_row.add_child(slider)
		var run_lab := Label.new()
		run_lab.text = "②再运行（点播 L；看完≠过关）"
		box.add_child(run_lab)
		var run := Button.new()
		run.text = "运行这一组（点播 L）"
		run.pressed.connect(func():
			# 只点播，绝不 report_station；看完≠过关
			s3_sim_played = true
			_play_video_key("L")
		)
		box.add_child(run)
		var final := Button.new()
		final.text = "提交核验"
		final.pressed.connect(_submit_s3_final)
		box.add_child(final)
		_set_focus(final)

	var back_step := Button.new()
	back_step.text = "画布上一步"
	back_step.pressed.connect(func():
		if s3_step > 0 and not s3_submitted_once:
			s3_step -= 1
			_show_s3()
	)
	box.add_child(back_step)
	_nav_back(box)


func _s3_step_tip() -> String:
	match s3_step:
		0:
			return "人们希望达到的温度，记在输入。"
		1:
			return "输出连到加热效果／食物温度。"
		2:
			return "从食物温度这边加上检测。"
		3:
			return "把检测结果送回比较。"
		4:
			return "改成：检测数据与期望比较。"
		_:
			return "先交你的图，再对照。"


func _s3_diagram_panel() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(1180, 160)
	var root := VBoxContainer.new()
	panel.add_child(root)
	var title := Label.new()
	title.text = "作图画布（布置中；提交后对照）"
	root.add_child(title)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	root.add_child(row)
	row.add_child(_s3_block("输入", _s3_input_label(), s3_input != ""))
	row.add_child(_s3_arrow("→"))
	row.add_child(_s3_block("计算", _s3_compute_label(), s3_compute != ""))
	row.add_child(_s3_arrow("→"))
	row.add_child(_s3_block("输出", _s3_output_label(), s3_output != ""))
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 10)
	root.add_child(row2)
	row2.add_child(_s3_block("检测", "食物温度→检测" if s3_detect else "（未放置）", s3_detect))
	row2.add_child(_s3_arrow("回边↑" if s3_edge else "…"))
	row2.add_child(_s3_block("回边", "送回比较端" if s3_edge else "（未拉回边）", s3_edge))
	var keep := Label.new()
	keep.text = "期望值仍保留" if not s3_replaced and s3_compute != "replace_setpoint" else "⚠ 不要删掉期望值"
	keep.modulate = Color(0.2, 0.5, 0.35) if not (s3_replaced or s3_compute == "replace_setpoint") else Color(0.7, 0.2, 0.1)
	root.add_child(keep)
	var loop := Label.new()
	loop.text = "回边：输出→检测→送回比较。非直饮水。"
	loop.modulate = Color(0.25, 0.4, 0.45)
	root.add_child(loop)
	return panel


func _s3_block(title: String, body: String, ok: bool) -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(200, 72)
	var v := VBoxContainer.new()
	p.add_child(v)
	var t := Label.new()
	t.text = title + (" ✓" if ok else "")
	t.modulate = Color(0.1, 0.55, 0.4) if ok else Color(0.35, 0.35, 0.35)
	v.add_child(t)
	var b := Label.new()
	b.text = body
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(b)
	return p


func _s3_arrow(txt: String) -> Label:
	var l := Label.new()
	l.text = txt
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l


func _s3_input_label() -> String:
	if s3_input == "setpoint_temp":
		return "设定的温度期望值"
	if s3_input == "heat_time_only":
		return "只写加热时间"
	if s3_input == "drink_temp":
		return "直饮水（错误）"
	return "（未选）"


func _s3_output_label() -> String:
	if s3_output == "heat_or_not":
		return "加热或不加热→食物温度"
	if s3_output == "beep_only":
		return "只发提示音"
	return "（未选）"


func _s3_compute_label() -> String:
	if s3_compute == "compare_then_command":
		return "检测数据与期望比较→指令"
	if s3_compute == "time_only":
		return "仍按时间生成指令"
	if s3_compute == "replace_setpoint":
		return "删掉期望（错误）"
	return "（未改）"


func _s3_option_row(box: VBoxContainer, title: String, options: Array, which: String) -> void:
	var lab := Label.new()
	lab.text = title
	box.add_child(lab)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	var current := ""
	match which:
		"input":
			current = s3_input
		"output":
			current = s3_output
		"compute":
			current = s3_compute
	for o in options:
		var b := Button.new()
		var oid := str(o.get("id"))
		b.text = str(o.get("text"))
		# 未作答零高亮；仅已选项用弱标记回显
		if current != "" and oid == current:
			b.text = "✓ " + b.text
			b.modulate = Color(0.85, 1.0, 0.9)
		b.pressed.connect(func(sel=oid):
			match which:
				"input":
					GameState.push_undo({"kind": "s3_field", "field": "s3_input", "prev": s3_input})
					s3_input = sel
				"output":
					GameState.push_undo({"kind": "s3_field", "field": "s3_output", "prev": s3_output})
					s3_output = sel
				"compute":
					GameState.push_undo({"kind": "s3_field", "field": "s3_compute", "prev": s3_compute})
					s3_compute = sel
					s3_replaced = (sel == "replace_setpoint")
			_toast("已选，可点下一步")
			_show_s3()
		)
		row.add_child(b)


func _submit_s3_draft() -> void:
	# 布置未齐时不解锁对照
	if s3_input == "" or s3_output == "" or not s3_detect or not s3_edge or s3_compute == "":
		_toast("先把输入、输出、检测、回边、计算补齐")
		return
	if s3_input == "drink_temp":
		_toast("主证据在微波炉图，直饮水以后再迁移。")
		s3_input = ""
		s3_step = 0
		_show_s3()
		return
	s3_submitted_once = true
	_toast("初稿已交。可对照后改。")
	_show_s3()


func _submit_s3_final() -> void:
	if not s3_sim_played:
		_toast("请先点「运行这一组（点播 L）。看完不等于过关」")
		return
	var payload := {
		"learnDone": s3_learn_done,
		"diagramKind": "microwave",
		"input": s3_input,
		"output": s3_output,
		"detect": s3_detect,
		"edgeBack": s3_edge,
		"compute": s3_compute,
		"replacedSetpoint": s3_replaced or s3_compute == "replace_setpoint",
		"twoProcesses": s3_two,
		"simPlayed": s3_sim_played,
		"edgeVideoPlayed": s3_edge_played,
		"setpoint": s3_setpoint,
	}
	ClassroomBridge.report_station("station3", payload)
	await GameState.state_changed
	if GameState.station_verified("station3"):
		_toast("S3 已核验" + ("，考核已开考" if GameState.exam_unlocked else ""))
		_show_map()
	else:
		GameState.misses["station3"] = int(GameState.misses.get("station3", 0)) + 1
		_toast(_miss_tip("station3"))


# ---------- Exam ----------
func _show_exam() -> void:
	screen = "exam"
	_clear_stage()
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	stage.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.custom_minimum_size = Vector2(1100, 0)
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
		layer.text = "基础层已答完" if not exam_include_challenge else "挑战层已答完"
		layer.add_theme_font_size_override("font_size", 22)
		box.add_child(layer)
		var done := Label.new()
		done.text = "可交卷。挑战层只加分，不扣基础。"
		box.add_child(done)
		var warn := Label.new()
		warn.text = "达标线为推荐待审，非已批准。"
		warn.modulate = Color(0.55, 0.35, 0.1)
		box.add_child(warn)
		var submit := Button.new()
		submit.text = "交卷"
		submit.pressed.connect(func():
			ClassroomBridge.submit_exam(exam_responses, true)
			await GameState.state_changed
			_toast("已交卷。达标线待审。")
			_show_map()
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
		tip.text = "按顺序点积木。未点完前不交卷。"
		box.add_child(tip)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		box.add_child(row)
		for c in cards:
			var b := Button.new()
			b.text = str(c.get("text", c))
			b.pressed.connect(func(t=str(c.get("text", c)), btn=b):
				order.append(t)
				btn.disabled = true
				if order.size() == cards.size():
					GameState.push_undo({"kind": "exam", "qid": qid, "prev_index": exam_index})
					exam_responses[qid] = order.duplicate()
					exam_index += 1
					_show_exam()
			)
			row.add_child(b)
	elif q.get("type") == "match":
		var left: Array = q.get("left", [])
		var right: Array = q.get("right", [])
		var info := Label.new()
		info.text = "先看左侧，再点对应右侧。"
		box.add_child(info)
		var state := {"i": 0, "map": {}}
		var cur := Label.new()
		if left.size() > 0:
			cur.text = "当前：" + str(left[0].get("text"))
		box.add_child(cur)
		for r in right:
			var b := Button.new()
			b.text = str(r.get("text"))
			b.pressed.connect(func(rt=str(r.get("text")), btn=b):
				var i := int(state["i"])
				if i >= left.size():
					return
				state["map"][str(left[i].get("text"))] = rt
				state["i"] = i + 1
				btn.disabled = true
				if int(state["i"]) >= left.size():
					GameState.push_undo({"kind": "exam", "qid": qid, "prev_index": exam_index})
					exam_responses[qid] = state["map"].duplicate()
					exam_index += 1
					_show_exam()
				else:
					cur.text = "当前：" + str(left[int(state["i"])].get("text"))
			)
			box.add_child(b)
	elif q.get("type") == "python_fill":
		var tmpl := Label.new()
		tmpl.text = str(q.get("template", ""))
		tmpl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(tmpl)
		var edit := LineEdit.new()
		edit.placeholder_text = "填空"
		if answered:
			edit.text = str(exam_responses.get(qid))
		box.add_child(edit)
		var ok := Button.new()
		ok.text = "下一题"
		ok.pressed.connect(func():
			GameState.push_undo({"kind": "exam", "qid": qid, "prev_index": exam_index})
			exam_responses[qid] = edit.text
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



func _attach_exam_diagram(box: VBoxContainer, q: Dictionary) -> void:
	var ref := str(q.get("diagramRef", "")).strip_edges()
	if ref == "":
		return
	var kind := str(q.get("diagramKind", "microwave")).strip_edges()
	if kind != "" and kind != "microwave":
		# 本课只展示微波炉图；直饮水等种类直接拒绝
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
			path = "res://assets/locked/S3-01.png"
			# 无反馈底／反例：说明不得写成「含反馈图」
			fallback_cap = "无反馈微波炉底图（反例）"
		"S3-02":
			path = "res://assets/placeholders/S3-02.png"
			fallback_cap = "参照：含反馈图（占位）"
		_:
			var unk := Label.new()
			unk.text = "示意图未配置。"
			unk.modulate = Color(0.55, 0.3, 0.1)
			box.add_child(unk)
			return
	# 若题库自带说明，优先用；但仍禁止把 S3-01 说成含反馈
	var cap_text := note if note != "" else fallback_cap
	if ref == "S3-01" and ("含反馈图" in cap_text) and ("无反馈" not in cap_text):
		cap_text = fallback_cap
	var cap := Label.new()
	cap.text = cap_text
	cap.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cap.modulate = Color(0.4, 0.4, 0.4)
	box.add_child(cap)
	var mw := _tex(path)
	if mw:
		var tr := TextureRect.new()
		tr.texture = mw
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.custom_minimum_size = Vector2(640, 200)
		box.add_child(tr)
	var ban := Label.new()
	ban.text = "不作直饮水图判分。"
	ban.modulate = Color(0.55, 0.3, 0.1)
	box.add_child(ban)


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
	if ctrl == null:
		focus_ring.visible = false
		return
	await get_tree().process_frame
	if not is_instance_valid(ctrl):
		return
	var r := ctrl.get_global_rect()
	# 脚底焦点环：落在控件下方，不挡脸
	focus_ring.visible = true
	focus_ring.global_position = Vector2(r.position.x, r.position.y + r.size.y - 6)
	focus_ring.size = Vector2(max(48, r.size.x), 14)
	focus_ring.color = Color(1.0, 0.85, 0.15, 0.4)


func _tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path)
	return null


func _play_video_key(key: String) -> void:
	if GameState.config.is_empty():
		_toast("配置未就绪，暂不能打开视频（不会提交）")
		return
	var videos: Dictionary = GameState.config.get("videos", {})
	if videos.is_empty():
		_toast("视频表为空，暂不能打开（不会提交）")
		return
	var rel := str(videos.get(key, ""))
	if rel == "":
		_toast("视频键 %s 路径为空（不会提交）" % key)
		return
	# Win7／Web：mp4 走同源 HTML5 点播（可暂停），不打进 pck 以控包体
	var url := "/assets/" + rel
	if OS.has_feature("web") and JavaScriptBridge.has_method("eval"):
		var js := """
		(function(){
		  var old=document.getElementById('g6l11-video-overlay');
		  if(old) old.remove();
		  var wrap=document.createElement('div');
		  wrap.id='g6l11-video-overlay';
		  wrap.style.cssText='position:fixed;inset:0;background:rgba(0,0,0,.55);z-index:9999;display:flex;align-items:center;justify-content:center;';
		  var box=document.createElement('div');
		  box.style.cssText='background:#111;padding:12px;border-radius:12px;max-width:90vw;';
		  var v=document.createElement('video');
		  v.src='%s'; v.controls=true; v.style.cssText='width:min(880px,86vw);height:auto;background:#000';
		  var close=document.createElement('button');
		  close.textContent='关闭'; close.style.cssText='display:block;margin:8px auto 0;padding:8px 16px;';
		  close.onclick=function(){ wrap.remove(); };
		  box.appendChild(v); box.appendChild(close); wrap.appendChild(box);
		  document.body.appendChild(wrap);
		  // 点播才播：创建后不自动 play，等用户点 controls 的播放
		})();
		""" % url
		JavaScriptBridge.eval(js, true)
		_toast("视频已打开：点播放，可暂停")
		return
	var res_path := "res://assets/" + rel
	if ResourceLoader.exists(res_path):
		video_player.stream = load(res_path)
		video_panel.visible = true
		# 不自动播：仅显示面板，等用户点播放／暂停
		_toast("点「播放／暂停」开始（默认可暂停）")
		return
	_toast("视频请用 Web 导出后同源点播：" + url)


func _toggle_video() -> void:
	if video_player.is_playing():
		video_player.paused = not video_player.paused
	else:
		video_player.play()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("undo_step"):
		_undo()
	if event.is_action_pressed("ui_cancel"):
		# close overlays / 回看剧情与先学卡（首次先学仍不可 Esc 跳过）
		if video_panel.visible:
			video_player.stop()
			video_panel.visible = false
		var kill_mask := false
		for n in stage.get_children():
			if str(n.name) == "Replay":
				n.queue_free()
				kill_mask = true
			elif str(n.name) == "LearnCard":
				var can := false
				if screen == "station1":
					can = s1_learn_done
				elif screen == "station2":
					can = s2_learn_done
				elif screen == "station3":
					can = s3_learn_done
				if can:
					n.queue_free()
					kill_mask = true
		if kill_mask:
			for n in stage.get_children():
				if str(n.name) == "DimMask":
					n.queue_free()
