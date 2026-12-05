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

# Exam
var exam_questions: Array = []
var exam_responses: Dictionary = {}
var exam_index: int = 0
var exam_include_challenge: bool = false


func _ready() -> void:
	add_to_group("g6l11_ui")
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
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
	video_panel.set_anchors_and_offsets_preset(PRESET_CENTER)
	video_panel.custom_minimum_size = Vector2(720, 420)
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
	_show_login()


func on_exam_paper(data: Dictionary) -> void:
	exam_questions = data.get("questions", [])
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
		_:
			_toast("已撤回")


func _reset_current() -> void:
	if screen in STATIONS:
		ClassroomBridge.reset_station(screen)
		_toast("本关进度已清，可重做")
		_open_station(screen)


func _replay_story() -> void:
	# 二刷：首帧起可关
	var p := PanelContainer.new()
	p.name = "Replay"
	p.set_anchors_and_offsets_preset(PRESET_CENTER)
	p.custom_minimum_size = Vector2(480, 220)
	stage.add_child(p)
	var v := VBoxContainer.new()
	p.add_child(v)
	var close := Button.new()
	close.text = "× 关闭回放"
	close.pressed.connect(func(): p.queue_free())
	v.add_child(close)
	var lab := Label.new()
	lab.text = "剧情回放（可随时关闭，不必逐句看完）"
	lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(lab)


func _show_login() -> void:
	screen = "login"
	_clear_stage()
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(PRESET_CENTER)
	box.custom_minimum_size = Vector2(520, 420)
	stage.add_child(box)
	var h := Label.new()
	h.text = "选班级，再选姓名登录"
	box.add_child(h)
	var warn := Label.new()
	warn.text = "本包尚未可上课。学生端没有教师大屏入口。"
	warn.modulate = Color(0.55, 0.35, 0.1)
	box.add_child(warn)
	var class_row := HBoxContainer.new()
	box.add_child(class_row)
	for cid in CLASSES:
		var b := Button.new()
		b.text = cid
		b.toggle_mode = true
		b.button_pressed = (cid == selected_class)
		b.pressed.connect(func(c=cid):
			selected_class = c
			ClassroomBridge.fetch_roster(c)
		)
		class_row.add_child(b)
	if roster_cache.is_empty() or str(roster_cache.get("testMode", true)):
		ClassroomBridge.fetch_roster(selected_class)
	var list := ItemList.new()
	list.custom_minimum_size = Vector2(500, 240)
	box.add_child(list)
	var students: Array = roster_cache.get("students", [])
	var filtered: Array = []
	for s in students:
		if str(s.get("classId")) == selected_class:
			filtered.append(s)
			list.add_item(str(s.get("name")))
	list.item_selected.connect(func(i):
		if i >= 0 and i < filtered.size():
			selected_student = str(filtered[i].get("id"))
	)
	var go := Button.new()
	go.text = "进入课堂"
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
	box.add_child(go)
	var guest := Button.new()
	guest.text = "名单外姓名（测试）"
	guest.pressed.connect(func():
		ClassroomBridge.login(selected_class, "", "测试生", true)
		await GameState.state_changed
		_show_intro()
	)
	box.add_child(guest)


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
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(PRESET_CENTER)
	box.custom_minimum_size = Vector2(700, 480)
	stage.add_child(box)
	var h := Label.new()
	h.text = "%s｜校园直饮水与热餐点「刚好能用」" % GameState.display_name
	box.add_child(h)
	var tip := Label.new()
	tip.text = "先完成上一站并核验，才能进下一站。"
	box.add_child(tip)
	_add_station_btn(box, "station1", "S1 直饮台／休息座（日常事件反馈）", true)
	var s1ok := GameState.station_verified("station1")
	_add_station_btn(box, "station2", "S2 值日室（人替设备看效果）", s1ok)
	var s2ok := GameState.station_verified("station2")
	_add_station_btn(box, "station3", "S3 作图板（微波炉含反馈图）", s2ok)
	var exam_btn := Button.new()
	exam_btn.text = "考核席" if GameState.exam_unlocked else "考核席（三站完成后自动开考）"
	exam_btn.disabled = not GameState.exam_unlocked
	exam_btn.pressed.connect(func():
		exam_include_challenge = false
		ClassroomBridge.exam_paper(false)
	)
	box.add_child(exam_btn)
	var redeem := Button.new()
	redeem.text = "奖励兑换（未对齐，会拒绝）"
	redeem.pressed.connect(func(): ClassroomBridge.redeem("shell-pending"))
	box.add_child(redeem)


func _add_station_btn(box: VBoxContainer, id: String, label: String, unlocked: bool) -> void:
	var b := Button.new()
	var status := ""
	if GameState.station_passed(id) and GameState.station_verified(id):
		status = "（已完成）"
	elif GameState.station_passed(id) and not GameState.station_verified(id):
		status = "（已做完，待核验——不必重做前置）"
	elif not unlocked:
		status = "（先完成上一处）"
	b.text = label + status
	b.disabled = not unlocked
	b.pressed.connect(func(): _open_station(id))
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
	var cfg: Dictionary = GameState.config.get("stations", {})
	var tq: Dictionary = cfg.get("threeQuestions", {}).get(station, {})
	var box := VBoxContainer.new()
	for k in ["what", "who", "check"]:
		var l := Label.new()
		l.text = str(tq.get(k, ""))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(l)
	return box


func _show_learn(station: String, on_done: Callable) -> void:
	var cfg: Dictionary = GameState.config.get("stations", {}).get("firstLearn", {}).get(station, {})
	var p := PanelContainer.new()
	p.set_anchors_and_offsets_preset(PRESET_CENTER)
	p.custom_minimum_size = Vector2(760, 480)
	stage.add_child(p)
	var v := VBoxContainer.new()
	p.add_child(v)
	var close := Button.new()
	close.text = "× 关闭先学卡"
	v.add_child(close)
	var title := Label.new()
	title.text = str(cfg.get("title", "先看一看"))
	v.add_child(title)
	for line in cfg.get("lines", []):
		var l := Label.new()
		l.text = str(line)
		v.add_child(l)
	var start := Button.new()
	start.text = "开始探究"
	v.add_child(start)
	close.pressed.connect(func():
		p.queue_free()
	)
	start.pressed.connect(func():
		p.queue_free()
		on_done.call()
	)
	_set_focus(start)


# ---------- S1 ----------
func _show_s1() -> void:
	screen = "station1"
	_clear_stage()
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	box.offset_left = 24
	box.offset_right = -24
	box.offset_top = 8
	box.offset_bottom = -8
	stage.add_child(box)
	box.add_child(_three_q("station1"))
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
			_toast("还不对，看看反馈是不是「怎么知道结果」")
	)
	box.add_child(submit)
	_set_focus(submit)
	_nav_back(box)


# ---------- S2 ----------
func _show_s2() -> void:
	screen = "station2"
	_clear_stage()
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	box.offset_left = 24
	box.offset_right = -24
	stage.add_child(box)
	box.add_child(_three_q("station2"))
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
			_toast("再想想：是人在看效果，还是机器自己知道？")
	)
	box.add_child(submit)
	_set_focus(submit)
	_nav_back(box)


func _add_choice_row(box: VBoxContainer, title: String, options: Array, field: String) -> void:
	var lab := Label.new()
	lab.text = title
	box.add_child(lab)
	var row := HBoxContainer.new()
	box.add_child(row)
	for o in options:
		var b := Button.new()
		b.text = str(o.get("text"))
		# 未作答零高亮：不给单个选项加特殊样式
		b.pressed.connect(func(oid=str(o.get("id")), f=field):
			GameState.push_undo({"kind": "s2_q", "field": f})
			set(f, oid)
			_toast("已选择")
		)
		row.add_child(b)


# ---------- S3 ----------
func _show_s3() -> void:
	screen = "station3"
	_clear_stage()
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	box.offset_left = 16
	box.offset_right = -16
	stage.add_child(box)
	box.add_child(_three_q("station3"))
	var note := Label.new()
	note.text = "主证据：教材无反馈微波炉图。不要画直饮水。S3-01 不作 K 回边底。"
	note.modulate = Color(0.5, 0.25, 0.1)
	box.add_child(note)
	var tex := _tex("res://assets/locked/S3-01.png")
	if tex:
		var tr := TextureRect.new()
		tr.texture = tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.custom_minimum_size = Vector2(700, 220)
		box.add_child(tr)
	# CHAR-player 四向表：只取一帧小头像示意，不整表当场景
	var player := _tex("res://assets/locked/CHAR-player.png")
	if player:
		var atlas := AtlasTexture.new()
		atlas.atlas = player
		var w := player.get_width()
		var h := player.get_height()
		# assume 4 directions in a strip or grid; take top-left cell
		atlas.region = Rect2(0, 0, max(1, int(w / 4.0)), max(1, int(h / 4.0)) if h >= w else h)
		var face := TextureRect.new()
		face.texture = atlas
		face.custom_minimum_size = Vector2(64, 64)
		face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		box.add_child(face)
	if not s3_learn_done:
		var learn := Button.new()
		learn.text = "打开先学卡"
		learn.pressed.connect(func():
			_show_learn("station3", func():
				s3_learn_done = true
				_show_s3()
			)
		)
		box.add_child(learn)
		_set_focus(learn)
		_nav_back(box)
		return
	var cfg: Dictionary = GameState.config.get("stations", {}).get("s3", {})
	_s3_option_row(box, "补输入", cfg.get("inputOptions", []), "input")
	_s3_option_row(box, "补输出", cfg.get("outputOptions", []), "output")
	var det := CheckButton.new()
	det.text = "放置「检测」块"
	det.button_pressed = s3_detect
	det.toggled.connect(func(on):
		GameState.push_undo({"kind": "s3_field", "field": "s3_detect", "prev": s3_detect})
		s3_detect = on
	)
	box.add_child(det)
	var edge := CheckButton.new()
	edge.text = "拉回边：检测结果送回比较"
	edge.button_pressed = s3_edge
	edge.toggled.connect(func(on):
		GameState.push_undo({"kind": "s3_field", "field": "s3_edge", "prev": s3_edge})
		s3_edge = on
	)
	box.add_child(edge)
	_s3_option_row(box, "改计算文案", cfg.get("computeOptions", []), "compute")
	var rep := CheckButton.new()
	rep.text = "（错误示范）只用检测数据、删掉设定期望值"
	rep.button_pressed = s3_replaced
	rep.toggled.connect(func(on): s3_replaced = on)
	box.add_child(rep)
	var submit := Button.new()
	submit.text = "提交初稿"
	submit.pressed.connect(_submit_s3_draft)
	box.add_child(submit)
	if s3_submitted_once:
		var edge_v := Button.new()
		edge_v.text = "教师向／首交后：看回边说明（K，点播）"
		edge_v.pressed.connect(func():
			s3_edge_played = true
			_play_video_key("K")
		)
		box.add_child(edge_v)
		var ph := _tex("res://assets/placeholders/S3-02.png")
		if ph:
			var tr2 := TextureRect.new()
			tr2.texture = ph
			tr2.custom_minimum_size = Vector2(480, 140)
			tr2.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr2.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			box.add_child(tr2)
		var e6 := Label.new()
		e6.text = "比无反馈时，多了哪两个过程？（可多选）"
		box.add_child(e6)
		for o in cfg.get("twoProcessOptions", []):
			var cb := CheckBox.new()
			cb.text = str(o.get("text"))
			cb.button_pressed = str(o.get("id")) in s3_two
			cb.toggled.connect(func(on, oid=str(o.get("id"))):
				if on and oid not in s3_two:
					s3_two.append(oid)
				elif not on and oid in s3_two:
					s3_two.erase(oid)
			)
			box.add_child(cb)
		var sim_row := HBoxContainer.new()
		box.add_child(sim_row)
		var slider := HSlider.new()
		slider.min_value = 40
		slider.max_value = 90
		slider.value = s3_setpoint
		slider.custom_minimum_size = Vector2(200, 20)
		slider.value_changed.connect(func(v): s3_setpoint = int(v))
		sim_row.add_child(slider)
		var run := Button.new()
		run.text = "运行这一组（看完≠过关）"
		run.pressed.connect(func():
			s3_sim_played = true
			_play_video_key("L")
		)
		sim_row.add_child(run)
		var final := Button.new()
		final.text = "提交核验（E5+E6）"
		final.pressed.connect(_submit_s3_final)
		box.add_child(final)
		_set_focus(final)
	else:
		_set_focus(submit)
	_nav_back(box)


func _s3_option_row(box: VBoxContainer, title: String, options: Array, which: String) -> void:
	var lab := Label.new()
	lab.text = title
	box.add_child(lab)
	var row := HBoxContainer.new()
	box.add_child(row)
	for o in options:
		var b := Button.new()
		b.text = str(o.get("text"))
		b.pressed.connect(func(oid=str(o.get("id"))):
			match which:
				"input":
					GameState.push_undo({"kind": "s3_field", "field": "s3_input", "prev": s3_input})
					s3_input = oid
				"output":
					GameState.push_undo({"kind": "s3_field", "field": "s3_output", "prev": s3_output})
					s3_output = oid
				"compute":
					GameState.push_undo({"kind": "s3_field", "field": "s3_compute", "prev": s3_compute})
					s3_compute = oid
					if oid == "replace_setpoint":
						s3_replaced = true
		)
		row.add_child(b)


func _submit_s3_draft() -> void:
	s3_submitted_once = true
	_toast("初稿已交，可对照后改；完整答案图仅此后出现")
	_show_s3()


func _submit_s3_final() -> void:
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
		_toast("S3 已核验，考核已开考" if GameState.exam_unlocked else "S3 已核验")
		_show_map()
	else:
		GameState.misses["station3"] = int(GameState.misses.get("station3", 0)) + 1
		_toast("检查：检测、回边、比较文案，且不要删掉期望值")


# ---------- Exam ----------
func _show_exam() -> void:
	screen = "exam"
	_clear_stage()
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	box.offset_left = 24
	box.offset_right = -24
	stage.add_child(box)
	if exam_questions.is_empty():
		var l := Label.new()
		l.text = "题库加载中或未开考"
		box.add_child(l)
		_nav_back(box)
		return
	if exam_index >= exam_questions.size():
		var done := Label.new()
		done.text = "已到末题。可提交；挑战层在基础提交后按需再开。"
		box.add_child(done)
		var submit := Button.new()
		submit.text = "交卷"
		submit.pressed.connect(func():
			ClassroomBridge.submit_exam(exam_responses, true)
			await GameState.state_changed
			_toast("已交卷。达标线为推荐待审，非已批准。")
			_show_map()
		)
		box.add_child(submit)
		if not exam_include_challenge:
			var ch := Button.new()
			ch.text = "解锁挑战层（只加分）"
			ch.pressed.connect(func():
				exam_include_challenge = true
				ClassroomBridge.exam_paper(true)
			)
			box.add_child(ch)
		_nav_back(box)
		return
	var q: Dictionary = exam_questions[exam_index]
	var head := Label.new()
	head.text = "第 %d／%d 题（%s）" % [exam_index + 1, exam_questions.size(), q.get("tier", "")]
	box.add_child(head)
	var prompt := Label.new()
	prompt.text = str(q.get("prompt"))
	prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(prompt)
	if q.get("type") in ["single_choice", "judgment"]:
		for o in q.get("options", []):
			var b := Button.new()
			b.text = str(o.get("text"))
			b.pressed.connect(func(oid=str(o.get("id")), qid=str(q.get("id"))):
				exam_responses[qid] = oid
				exam_index += 1
				_show_exam()
			)
			box.add_child(b)
	elif q.get("type") in ["order", "blocks"]:
		var cards: Array = q.get("cards", [])
		var order: Array = []
		var row := HBoxContainer.new()
		box.add_child(row)
		for c in cards:
			var b := Button.new()
			b.text = str(c.get("text", c))
			b.pressed.connect(func(t=str(c.get("text", c)), btn=b):
				order.append(t)
				btn.disabled = true
				if order.size() == cards.size():
					exam_responses[str(q.get("id"))] = order
					exam_index += 1
					_show_exam()
			)
			row.add_child(b)
	elif q.get("type") == "match":
		# simplified pairwise: build mapping by sequential picks
		var left: Array = q.get("left", [])
		var right: Array = q.get("right", [])
		var info := Label.new()
		info.text = "点选配对：先点左侧含义对应的右侧（按出现顺序）"
		box.add_child(info)
		# For skeleton: one-click auto-map by shuffled display order using visible texts
		var auto := Button.new()
		auto.text = "按题意完成配对（骨架）"
		auto.pressed.connect(func():
			var mapping := {}
			# Student still chooses: present right buttons for left[0], then left[1] via dialogs is heavy;
			# Use two-step buttons below.
			_toast("请依次点右侧选项完成配对")
		)
		box.add_child(auto)
		var state := {"i": 0, "map": {}}
		var cur := Label.new()
		if left.size() > 0:
			cur.text = "当前左侧：" + str(left[0].get("text"))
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
					exam_responses[str(q.get("id"))] = state["map"]
					exam_index += 1
					_show_exam()
				else:
					cur.text = "当前左侧：" + str(left[int(state["i"])].get("text"))
			)
			box.add_child(b)
	elif q.get("type") == "python_fill":
		var tmpl := Label.new()
		tmpl.text = str(q.get("template", ""))
		box.add_child(tmpl)
		var edit := LineEdit.new()
		edit.placeholder_text = "填空"
		box.add_child(edit)
		var ok := Button.new()
		ok.text = "下一题"
		ok.pressed.connect(func():
			exam_responses[str(q.get("id"))] = edit.text
			exam_index += 1
			_show_exam()
		)
		box.add_child(ok)
	else:
		var skip := Button.new()
		skip.text = "跳过此题型（骨架）"
		skip.pressed.connect(func():
			exam_index += 1
			_show_exam()
		)
		box.add_child(skip)
	_nav_back(box)


func _nav_back(box: VBoxContainer) -> void:
	var back := Button.new()
	back.text = "回地图"
	back.pressed.connect(_show_map)
	box.add_child(back)


func _set_focus(ctrl: Control) -> void:
	if ctrl == null:
		return
	await get_tree().process_frame
	var r := ctrl.get_global_rect()
	focus_ring.visible = true
	focus_ring.global_position = Vector2(r.position.x, r.position.y + r.size.y - 8)
	focus_ring.size = Vector2(max(40, r.size.x), 12)


func _tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path)
	return null


func _play_video_key(key: String) -> void:
	var videos: Dictionary = GameState.config.get("videos", {})
	var rel := str(videos.get(key, ""))
	if rel == "":
		_toast("视频尚未配置")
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
		# close overlays
		if video_panel.visible:
			video_player.stop()
			video_panel.visible = false
