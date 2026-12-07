extends PanelContainer
## Displays the stages of one calculation already evaluated by FeedbackExperiment.

signal completed

const UI := preload("res://scripts/ui_style.gd")
const ACTIVE := Color("cde1cc")
const WARM := Color("f1d29d")

var _step_panels: Array[PanelContainer] = []
var _readouts: Array[Label] = []
var _links: Array[Label] = []
var _footnote: Label
var _trial: Dictionary
var _plan: Dictionary
var _playback: Tween


func _ready() -> void:
	add_theme_stylebox_override("panel", UI.box(UI.PAPER, UI.LINE, 12, Vector2(12, 10)))
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 7)
	add_child(content)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	content.add_child(row)
	for name in ["检测", "计算", "执行"]:
		if not _step_panels.is_empty():
			var link := _label("→", 21)
			link.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			row.add_child(link)
			_links.append(link)
		var tile := PanelContainer.new()
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.custom_minimum_size.y = 82
		row.add_child(tile)
		_step_panels.append(tile)
		var column := VBoxContainer.new()
		tile.add_child(column)
		column.add_child(_label(name, 17))
		var text := _label("等待", 15)
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		column.add_child(text)
		_readouts.append(text)
	_footnote = _label("运行后，观察读数是否到达计算端。", 15)
	_footnote.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(_footnote)
	for panel in _step_panels:
		panel.add_theme_stylebox_override("panel", UI.box(UI.SAND, UI.LINE, 9, Vector2(10, 6)))


func play_trial(trial: Dictionary, plan: Dictionary) -> void:
	if _playback != null:
		return
	_trial = trial
	_plan = plan
	_playback = create_tween()
	for step in range(1, 5):
		_playback.tween_interval(0.43)
		_playback.tween_callback(_show_step.bind(step))
	_playback.tween_interval(0.45)
	_playback.finished.connect(func():
		_playback = null
		completed.emit()
	)


func _show_step(step: int) -> void:
	var timer_mode: bool = _plan.get("compute") == "time_only"
	var transmitted := bool(_plan.get("edgeBack")) and _trial.get("detected") != null
	match step:
		1:
			var sensor: Variant = _trial.get("detected")
			_set_tile(0, "读到 %s ℃" % str(sensor) if sensor != null else "没有读数", ACTIVE)
			_set_text(_footnote, "食物温度先被检测。" if sensor != null else "设备没有测到食物温度。")
		2:
			_links[0].text = "→" if transmitted else "×"
			_links[0].add_theme_color_override("font_color", UI.TEAL if transmitted else Color("924627"))
			if timer_mode:
				_set_tile(1, "按剩余时间", WARM)
				_set_text(_footnote, "原方案的加热指令由计时决定。")
			else:
				_set_tile(1, str(_trial["comparison"]), ACTIVE)
				_set_text(_footnote, "实测值回到计算端，与期望值比较。" if transmitted else "检测值还没有送到计算端。")
		3:
			var heats: bool = _trial["command"] == "继续加热"
			_links[1].add_theme_color_override("font_color", UI.TEAL)
			_set_tile(2, str(_trial["command"]), WARM if heats else ACTIVE)
		4:
			if _trial.get("nextDetection") != null:
				_set_text(_footnote, "这次执行以后重新检测，读到 %d ℃。" % _trial["nextDetection"])
			elif timer_mode and _trial["command"] == "继续加热":
				_set_text(_footnote, "本轮模拟温度升到 %d ℃，定时方案没有用这条结果来比较。" % _trial["timerNext"])
			else:
				_set_text(_footnote, "可以回到图上检查检测、回传和计算规则。")


func _set_tile(index: int, value: String, color: Color) -> void:
	_step_panels[index].add_theme_stylebox_override("panel", UI.box(color, UI.LINE, 9, Vector2(10, 6)))
	_set_text(_readouts[index], value)


func _set_text(label: Label, text: String) -> void:
	label.text = text


func _label(text: String, points: int) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", points)
	return label
