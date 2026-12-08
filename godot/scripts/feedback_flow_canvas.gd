extends VBoxContainer
## Interactive closed-loop feedback flowchart builder & live signal simulator (G6L11 S3).
## Matches textbook p.55 microwave feedback diagram: Input -> Compute -> Output -> Food Temp -> Detect -> Feedback back to Input.

signal diagram_changed(state: Dictionary)
signal sim_verified(passed: bool, summary: String)

const UI := preload("res://scripts/ui_style.gd")
const FX := preload("res://scripts/feedback_fx.gd")

const INK := Color("173135")
const PAPER := Color("fffdf6")
const SLOT_BG := Color("f5eedc")
const COMPUTE_BG := Color("e2cea9")
const DETECT_BG := Color("d2f2e3")
const WIRE_MAIN := Color("1b95c4")
const WIRE_FB := Color("198772")
const WIRE_WARN := Color("d9534f")
const GOLD := Color("f5a623")

var input_id: String = ""
var compute_id: String = "time_only"
var output_id: String = ""
var detect_id: String = ""
var edge_to_detect: bool = false
var edge_to_input: bool = false
var selected_slot: String = "input"
var selected_port: String = ""
var dragging_port: String = ""
var drag_mouse_pos: Vector2 = Vector2.ZERO

var target_temp: int = 60
var live_temp: float = 28.0
var sim_running: bool = false
var sim_has_result: bool = false
var sim_case: int = 0
var sim_progress: float = 0.0
var sim_passed_cases: Dictionary = {}
var sim_message: String = "先点画布里的空框填积木，再拖线（或依次点两个小点）连出反馈回边！"
var sim_error: bool = false

var _canvas: Control
var _status_lab: Label
var _palette_box: HFlowContainer
var _palette_title: Label
var _temp_slider: HSlider
var _temp_val_lab: Label
var _btn_sim_cold: Button
var _btn_sim_warm: Button
var _undo_stack: Array = []

var _slot_rects: Dictionary = {}
var _port_points: Dictionary = {}
var _font: Font


func restore_state(saved: Dictionary) -> void:
	if saved.is_empty():
		return
	input_id = str(saved.get("input", input_id))
	compute_id = str(saved.get("compute", compute_id))
	output_id = str(saved.get("output", output_id))
	detect_id = str(saved.get("detectId", detect_id))
	edge_to_detect = bool(saved.get("edgeToDetect", edge_to_detect))
	edge_to_input = bool(saved.get("edgeToInput", edge_to_input))
	target_temp = int(saved.get("targetTemp", target_temp))
	var passed_arr: Array = saved.get("passedCases", [])
	sim_passed_cases.clear()
	for c in passed_arr:
		sim_passed_cases[int(c)] = true
	if is_node_ready():
		_temp_slider.value = target_temp
		_refresh_sim_buttons()
		_rebuild_palette()
		_canvas.queue_redraw()
		_emit_state()


func _ready() -> void:
	_font = load("res://assets/ui/fonts/NotoSansCJKsc-UI.otf")
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 5)

	# Status banner
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 8)
	add_child(top_bar)
	_status_lab = Label.new()
	_status_lab.text = sim_message
	_status_lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_lab.add_theme_font_size_override("font_size", 14)
	_status_lab.add_theme_color_override("font_color", UI.TEAL)
	top_bar.add_child(_status_lab)

	var undo_btn := Button.new()
	undo_btn.text = "← 撤回"
	undo_btn.pressed.connect(_undo)
	top_bar.add_child(undo_btn)

	var clear_btn := Button.new()
	clear_btn.text = "重画"
	clear_btn.pressed.connect(_reset_diagram)
	top_bar.add_child(clear_btn)

	# Drawing canvas (sized to fit 1280x720 cleanly with slider + sim buttons visible in one screen)
	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(0, 210)
	frame.add_theme_stylebox_override("panel", UI.box(Color.WHITE, UI.LINE, 10, Vector2(4, 4)))
	add_child(frame)

	_canvas = Control.new()
	_canvas.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	_canvas.draw.connect(_draw_diagram)
	_canvas.gui_input.connect(_on_canvas_input)
	frame.add_child(_canvas)

	# Toolbox palette for selected slot
	var pal_panel := PanelContainer.new()
	pal_panel.add_theme_stylebox_override("panel", UI.box(UI.SAND, UI.LINE, 9, Vector2(10, 5)))
	add_child(pal_panel)
	var pal_v := VBoxContainer.new()
	pal_v.add_theme_constant_override("separation", 4)
	pal_panel.add_child(pal_v)
	_palette_title = Label.new()
	_palette_title.add_theme_font_size_override("font_size", 13)
	_palette_title.add_theme_color_override("font_color", INK)
	pal_v.add_child(_palette_title)
	_palette_box = HFlowContainer.new()
	_palette_box.add_theme_constant_override("h_separation", 8)
	_palette_box.add_theme_constant_override("v_separation", 4)
	pal_v.add_child(_palette_box)

	# Target temperature slider + live simulation controls
	var slider_row := HBoxContainer.new()
	slider_row.add_theme_constant_override("separation", 10)
	add_child(slider_row)
	var s_lbl := Label.new()
	s_lbl.text = "设定目标温度："
	s_lbl.add_theme_font_size_override("font_size", 14)
	s_lbl.add_theme_color_override("font_color", INK)
	slider_row.add_child(s_lbl)
	var btn_minus := Button.new()
	btn_minus.text = "-5℃"
	btn_minus.custom_minimum_size = Vector2(54, 30)
	btn_minus.pressed.connect(func():
		_temp_slider.value = maxf(_temp_slider.min_value, _temp_slider.value - 5.0)
	)
	slider_row.add_child(btn_minus)
	_temp_slider = HSlider.new()
	_temp_slider.min_value = 45
	_temp_slider.max_value = 75
	_temp_slider.step = 5
	_temp_slider.value = target_temp
	_temp_slider.custom_minimum_size.y = 28
	_temp_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_temp_slider.value_changed.connect(func(v: float):
		target_temp = int(v)
		_temp_val_lab.text = "%d ℃" % target_temp
		sim_passed_cases.clear()
		sim_has_result = false
		_refresh_sim_buttons()
		_rebuild_palette()
		_emit_state()
		_canvas.queue_redraw()
	)
	slider_row.add_child(_temp_slider)
	var btn_plus := Button.new()
	btn_plus.text = "+5℃"
	btn_plus.custom_minimum_size = Vector2(54, 30)
	btn_plus.pressed.connect(func():
		_temp_slider.value = minf(_temp_slider.max_value, _temp_slider.value + 5.0)
	)
	slider_row.add_child(btn_plus)
	_temp_val_lab = Label.new()
	_temp_val_lab.text = "%d ℃" % target_temp
	_temp_val_lab.custom_minimum_size = Vector2(54, 0)
	_temp_val_lab.add_theme_font_size_override("font_size", 15)
	_temp_val_lab.add_theme_color_override("font_color", UI.TEAL)
	slider_row.add_child(_temp_val_lab)

	var sim_bar := HBoxContainer.new()
	sim_bar.add_theme_constant_override("separation", 10)
	add_child(sim_bar)
	_btn_sim_cold = Button.new()
	_btn_sim_cold.custom_minimum_size.y = 36
	_btn_sim_cold.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_sim_cold.pressed.connect(func(): _run_sim(0))
	sim_bar.add_child(_btn_sim_cold)
	_btn_sim_warm = Button.new()
	_btn_sim_warm.custom_minimum_size.y = 36
	_btn_sim_warm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_sim_warm.pressed.connect(func(): _run_sim(1))
	sim_bar.add_child(_btn_sim_warm)

	_refresh_sim_buttons()
	_rebuild_palette()
	_emit_state()


func _refresh_sim_buttons() -> void:
	if _btn_sim_cold == null or _btn_sim_warm == null:
		return
	if sim_passed_cases.has(0):
		_btn_sim_cold.text = "✓ 试跑①通过：凉饭热到 %d℃ 停" % target_temp
	else:
		_btn_sim_cold.text = "试跑①：凉饭 28℃（目标 %d℃）" % target_temp
	if sim_passed_cases.has(1):
		_btn_sim_warm.text = "✓ 试跑②通过：热饭 80℃ 不加热"
	else:
		_btn_sim_warm.text = "试跑②：热饭 80℃（目标 %d℃）" % target_temp


func get_diagram_state() -> Dictionary:
	return {
		"input": input_id,
		"compute": compute_id,
		"output": output_id,
		"detect": detect_id == "temp_sensor",
		"detectId": detect_id,
		"edgeToDetect": edge_to_detect,
		"edgeToInput": edge_to_input,
		"edgeBack": edge_to_detect and edge_to_input,
		"replacedSetpoint": compute_id == "replace_setpoint",
		"targetTemp": target_temp,
		"passedCases": sim_passed_cases.keys(),
		"simCasesPassed": sim_passed_cases.size(),
		"isComplete": _is_diagram_correct(),
	}


func _is_diagram_correct() -> bool:
	return (
		input_id == "setpoint_temp"
		and compute_id == "compare_then_command"
		and output_id == "heat_or_not"
		and detect_id == "temp_sensor"
		and edge_to_detect
		and edge_to_input
	)


func _push_undo() -> void:
	_undo_stack.append({
		"input": input_id,
		"compute": compute_id,
		"output": output_id,
		"detect": detect_id,
		"e1": edge_to_detect,
		"e2": edge_to_input,
	})


func _undo() -> void:
	if _undo_stack.is_empty():
		_set_status("没有可撤回的画图步骤。", false)
		return
	var snap: Dictionary = _undo_stack.pop_back()
	input_id = str(snap["input"])
	compute_id = str(snap["compute"])
	output_id = str(snap["output"])
	detect_id = str(snap["detect"])
	edge_to_detect = bool(snap["e1"])
	edge_to_input = bool(snap["e2"])
	selected_port = ""
	sim_running = false
	sim_has_result = false
	sim_passed_cases.clear()
	_refresh_sim_buttons()
	_set_status("已撤回上一步。", false)
	_rebuild_palette()
	_emit_state()
	_canvas.queue_redraw()


func _reset_diagram() -> void:
	_push_undo()
	input_id = ""
	compute_id = "time_only"
	output_id = ""
	detect_id = ""
	edge_to_detect = false
	edge_to_input = false
	selected_slot = "input"
	selected_port = ""
	sim_running = false
	sim_has_result = false
	sim_passed_cases.clear()
	_refresh_sim_buttons()
	_set_status("画布已重置为无反馈原图，请重新补齐反馈流程图。", false)
	_rebuild_palette()
	_emit_state()
	_canvas.queue_redraw()


func _set_status(msg: String, is_err: bool) -> void:
	sim_message = msg
	sim_error = is_err
	if _status_lab != null:
		_status_lab.text = msg
		_status_lab.add_theme_color_override("font_color", WIRE_WARN if is_err else UI.TEAL)


func _emit_state() -> void:
	diagram_changed.emit(get_diagram_state())


func _shuffle(items: Array, salt: String) -> Array:
	var sid := GameState.student_id if not GameState.student_id.is_empty() else "s3"
	var keyed: Array = []
	for it in items:
		var h := (sid + "|" + salt + "|" + str(it["id"])).sha256_text()
		keyed.append({"h": h, "v": it})
	keyed.sort_custom(func(a, b): return str(a["h"]) < str(b["h"]))
	var out: Array = []
	for p in keyed:
		out.append(p["v"])
	return out


func _slot_options(slot: String) -> Array:
	match slot:
		"input":
			return _shuffle([
				{"id": "heat_time_only", "text": "只写加热时间"},
				{"id": "setpoint_temp", "text": "温度阈值(%d℃)" % target_temp},
				{"id": "drink_temp", "text": "直饮水温度"},
			], "flow_in")
		"compute":
			return _shuffle([
				{"id": "time_only", "text": "按加热挡位和时间，生成指令"},
				{"id": "replace_setpoint", "text": "只用检测数据，删掉设定阈值"},
				{"id": "compare_then_command", "text": "检测数据与阈值比较，生成指令"},
			], "flow_cmp")
		"output":
			return _shuffle([
				{"id": "beep_only", "text": "只发出提示音"},
				{"id": "heat_or_not", "text": "微波炉加热或不加热"},
			], "flow_out")
		"detect":
			return _shuffle([
				{"id": "paint", "text": "给外壳换颜色"},
				{"id": "temp_sensor", "text": "检测食物温度"},
				{"id": "louder", "text": "把提示音开大"},
			], "flow_det")
	return []


func _label_for(slot: String, id: String) -> String:
	if id.is_empty():
		match slot:
			"input": return "点此填【输入】"
			"output": return "点此填【输出】"
			"detect": return "点此放【检测】"
			_: return "点此改【计算】"
	for opt in _slot_options(slot):
		if str(opt["id"]) == id:
			return str(opt["text"])
	return id


func _rebuild_palette() -> void:
	if _palette_box == null:
		return
	for c in _palette_box.get_children():
		c.queue_free()
	var titles := {
		"input": "当前选中【输入端】：选积木填入",
		"compute": "当前选中【计算环节】：选积木改规则",
		"output": "当前选中【输出端】：选积木填入",
		"detect": "当前选中【检测环节】：选积木放进回路",
	}
	_palette_title.text = str(titles.get(selected_slot, "点选画布中的框来编辑，或拖动小点连线"))
	var current_val := ""
	match selected_slot:
		"input": current_val = input_id
		"compute": current_val = compute_id
		"output": current_val = output_id
		"detect": current_val = detect_id
	for opt in _slot_options(selected_slot):
		var oid := str(opt["id"])
		var btn := Button.new()
		btn.text = ("✓ " if oid == current_val else "+ ") + str(opt["text"])
		if oid == current_val:
			UI.emphasize(btn)
		btn.pressed.connect(func():
			_apply_slot_choice(selected_slot, oid)
		)
		_palette_box.add_child(btn)


func _apply_slot_choice(slot: String, oid: String) -> void:
	_push_undo()
	sim_running = false
	sim_has_result = false
	sim_passed_cases.clear()
	_refresh_sim_buttons()
	match slot:
		"input":
			input_id = oid
			selected_slot = "compute"
			_set_status("已填入输入端！下一步请修改【计算】环节规则。", false)
		"compute":
			compute_id = oid
			selected_slot = "output"
			_set_status("已更新计算环节！下一步请填入【输出】动作。", false)
		"output":
			output_id = oid
			selected_slot = "detect"
			_set_status("已填入输出端！请在下方放入【检测】块，再把小点连成闭环！", false)
		"detect":
			detect_id = oid
			_set_status("已放入检测块！请按住小点拖线（或依次点选两点）连出右侧与左侧回边。", false)
	_rebuild_palette()
	_emit_state()
	_canvas.queue_redraw()


func _run_sim(case_idx: int) -> void:
	sim_case = case_idx
	sim_running = true
	sim_has_result = true
	sim_progress = 0.0
	var temp_start := 28 if case_idx == 0 else 80
	live_temp = float(temp_start)
	if not _is_diagram_correct():
		var reason := _diagnose_diagram()
		_set_status("试跑失败：" + reason, true)
		FX.shake(_canvas, 10.0)
		sim_verified.emit(false, "FAIL:" + reason)
	else:
		sim_verified.emit(false, "正在运行闭环测试…")
		if case_idx == 0:
			_set_status("正在运行（%d℃ 凉饭）：检测→回传→比较(%d<%d)→加热到 %d℃ 自动停！" % [temp_start, temp_start, target_temp, target_temp], false)
		else:
			_set_status("正在运行（%d℃ 热饭）：检测→回传→比较(%d≥%d)→立刻不加热，防止过热！" % [temp_start, temp_start, target_temp], false)
	_canvas.queue_redraw()


func _diagnose_diagram() -> String:
	if input_id != "setpoint_temp":
		selected_slot = "input"
		_rebuild_palette()
		return "输入端还没有设定「温度阈值(%d℃)」，机器不知道目标温度。" % target_temp
	if output_id != "heat_or_not":
		selected_slot = "output"
		_rebuild_palette()
		return "输出端不是「微波炉加热或不加热」，无法控制食物温度。"
	if detect_id != "temp_sensor":
		selected_slot = "detect"
		_rebuild_palette()
		return "下方还没有放入「检测食物温度」模块，机器测不到温度。"
	if not edge_to_detect:
		return "还没把右侧「食物温度」连到「检测」模块！请拖动或依次点选右侧两个小点。"
	if not edge_to_input:
		return "还没把「检测」结果连回左侧「输入端」！请拖动或依次点选左侧两个小点画出反馈回边。"
	if compute_id == "replace_setpoint":
		selected_slot = "compute"
		_rebuild_palette()
		return "计算环节删掉了设定阈值，没有目标温度就无法比较！"
	if compute_id != "compare_then_command":
		selected_slot = "compute"
		_rebuild_palette()
		return "计算环节还是老方法（只按挡位和时间），没有把检测数据与阈值比较！"
	return "请再检查流程图各环节。"


func _process(delta: float) -> void:
	if not sim_running:
		return
	sim_progress += delta * 0.48
	if _is_diagram_correct():
		if sim_case == 0:
			live_temp = lerpf(28.0, float(target_temp), clampf(sim_progress * 1.15, 0.0, 1.0))
		else:
			live_temp = 80.0
	else:
		live_temp = lerpf(28.0 if sim_case == 0 else 80.0, 96.0, clampf(sim_progress, 0.0, 1.0))
	if sim_progress >= 1.0:
		sim_progress = 1.0
		sim_running = false
		if _is_diagram_correct():
			sim_passed_cases[sim_case] = true
			_refresh_sim_buttons()
			FX.play_chime_ok(self)
			if sim_passed_cases.size() >= 2:
				_set_status("✓ 两组闭环试跑全部通过！现在可以点底部按钮去核验。", false)
				sim_verified.emit(true, "两组闭环试跑均通过")
			else:
				var other := "试跑②（热饭 80℃）" if sim_case == 0 else "试跑①（凉饭 28℃）"
				_set_status("✓ 本组试跑通过！再点「%s」测试另一组。" % other, false)
				sim_verified.emit(false, "还需完成另一组试跑")
			_emit_state()
	_canvas.queue_redraw()


func _compute_layout() -> void:
	var w := _canvas.size.x
	var h := _canvas.size.y
	if w <= 10.0 or h <= 10.0:
		return
	var top_y := h * 0.16
	var box_h := minf(84.0, h * 0.34)
	var in_w := w * 0.215
	var cmp_w := w * 0.285
	var out_w := w * 0.21
	var in_x := w * 0.025
	var cmp_x := in_x + in_w + w * 0.045
	var out_x := cmp_x + cmp_w + w * 0.045
	var temp_x := out_x + out_w + w * 0.04

	_slot_rects["input"] = Rect2(in_x, top_y, in_w, box_h * 0.72)
	_slot_rects["compute"] = Rect2(cmp_x, top_y - 6.0, cmp_w, box_h + 12.0)
	_slot_rects["output"] = Rect2(out_x, top_y, out_w, box_h * 0.72)
	var det_w := w * 0.25
	var det_h := minf(44.0, h * 0.19)
	var det_x := w * 0.50 - det_w * 0.5
	var det_y := h * 0.74
	_slot_rects["detect"] = Rect2(det_x, det_y, det_w, det_h)

	_port_points["temp_out"] = Vector2(minf(w - 38.0, temp_x + 32.0), top_y + box_h * 0.36 + 20.0)
	_port_points["detect_right"] = Vector2(det_x + det_w, det_y + det_h * 0.5)
	_port_points["detect_left"] = Vector2(det_x, det_y + det_h * 0.5)
	_port_points["input_fb"] = Vector2(in_x + in_w * 0.5, top_y + box_h * 0.72 + 24.0)


func _on_canvas_input(event: InputEvent) -> void:
	_compute_layout()
	if event is InputEventMouseMotion and not dragging_port.is_empty():
		drag_mouse_pos = event.position
		_canvas.queue_redraw()
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var pos: Vector2 = event.position
		if event.pressed:
			for pname in ["temp_out", "detect_right", "detect_left", "input_fb"]:
				var pt: Vector2 = _port_points.get(pname, Vector2(-999, -999))
				if pos.distance_to(pt) <= 38.0:
					dragging_port = str(pname)
					drag_mouse_pos = pos
					_canvas.queue_redraw()
					return
			for sname in ["input", "compute", "output", "detect"]:
				var r: Rect2 = _slot_rects.get(sname, Rect2())
				if r.has_point(pos):
					selected_slot = str(sname)
					selected_port = ""
					dragging_port = ""
					_rebuild_palette()
					_canvas.queue_redraw()
					return
		else:
			if not dragging_port.is_empty():
				var start_port := dragging_port
				dragging_port = ""
				var drop_port := ""
				for pname in ["temp_out", "detect_right", "detect_left", "input_fb"]:
					var pt: Vector2 = _port_points.get(pname, Vector2(-999, -999))
					if pos.distance_to(pt) <= 48.0:
						drop_port = str(pname)
						break
				if not drop_port.is_empty() and drop_port != start_port:
					selected_port = start_port
					_handle_port_click(drop_port)
				else:
					_handle_port_click(start_port)
				_canvas.queue_redraw()
				return


func _handle_port_click(pname: String) -> void:
	if selected_port.is_empty():
		selected_port = pname
		if pname == "temp_out":
			_set_status("已选中右侧小点！请点（或拖到）下方【检测】右边的小点完成连线。", false)
		elif pname == "detect_left":
			_set_status("已选中【检测】左小点！请点（或拖到）左上【输入端】下方小点画反馈回边。", false)
		elif pname == "detect_right":
			_set_status("已选中【检测】右小点！请点右侧「食物温度」下方小点完成连线。", false)
		elif pname == "input_fb":
			_set_status("已选中【输入端】回边小点！请点下方【检测】左小点画出反馈回边。", false)
		_canvas.queue_redraw()
		return

	if selected_port == pname:
		selected_port = ""
		_canvas.queue_redraw()
		return

	var pair := [selected_port, pname]
	selected_port = ""
	if "temp_out" in pair and "detect_right" in pair:
		_push_undo()
		edge_to_detect = true
		sim_passed_cases.clear()
		sim_has_result = false
		_refresh_sim_buttons()
		FX.play_chime_ok(self)
		if edge_to_input:
			_set_status("✓ 反馈回路已连齐！点下方「试跑①」和「试跑②」检验闭环效果。", false)
		else:
			_set_status("✓ 右侧已连通！再把【检测】左小点连回【输入端】下方小点。", false)
		_emit_state()
	elif "detect_left" in pair and "input_fb" in pair:
		_push_undo()
		edge_to_input = true
		sim_passed_cases.clear()
		sim_has_result = false
		_refresh_sim_buttons()
		FX.play_chime_ok(self)
		if edge_to_detect:
			_set_status("✓ 反馈回路已连齐！点下方「试跑①」和「试跑②」检验闭环效果。", false)
		else:
			_set_status("✓ 左侧反馈回边已连通！还差右侧「食物温度」连到【检测】右小点。", false)
		_emit_state()
	else:
		FX.play_error_tone(self)
		FX.shake(_canvas, 7.0)
		_set_status("这两个点不配对哦！请按：食物温度 → 检测 → 输入端 依次连线。", true)
	_canvas.queue_redraw()


func _draw_arrow(from: Vector2, to: Vector2, col: Color, width: float = 3.0) -> void:
	_canvas.draw_line(from, to, col, width, true)
	var dir := (to - from).normalized()
	var perp := Vector2(-dir.y, dir.x)
	var head := PackedVector2Array([to, to - dir * 11.0 + perp * 6.0, to - dir * 11.0 - perp * 6.0])
	_canvas.draw_colored_polygon(head, col)


func _draw_wrapped(rect: Rect2, txt: String, fsize: int, col: Color) -> void:
	if _font == null:
		return
	var max_w := rect.size.x - 16.0
	var lines: Array[String] = []
	var cur := ""
	for i in range(txt.length()):
		var ch := txt.substr(i, 1)
		if _font.get_string_size(cur + ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x > max_w and not cur.is_empty():
			lines.append(cur)
			cur = ch
		else:
			cur += ch
	if not cur.is_empty():
		lines.append(cur)
	var line_h := float(fsize) + 4.0
	var start_y := rect.position.y + (rect.size.y - lines.size() * line_h) * 0.5 + float(fsize) * 0.85
	for idx in range(lines.size()):
		var lw := _font.get_string_size(lines[idx], HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
		var lx := rect.position.x + (rect.size.x - lw) * 0.5
		_canvas.draw_string(_font, Vector2(lx, start_y + idx * line_h), lines[idx], HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, col)


func _draw_diagram() -> void:
	_compute_layout()
	if _slot_rects.is_empty():
		return
	var r_in: Rect2 = _slot_rects["input"]
	var r_cmp: Rect2 = _slot_rects["compute"]
	var r_out: Rect2 = _slot_rects["output"]
	var r_det: Rect2 = _slot_rects["detect"]
	var p_temp: Vector2 = _port_points["temp_out"]
	var p_dr: Vector2 = _port_points["detect_right"]
	var p_dl: Vector2 = _port_points["detect_left"]
	var p_ifb: Vector2 = _port_points["input_fb"]

	if _font != null:
		_canvas.draw_string(_font, Vector2(r_in.position.x + r_in.size.x * 0.36, r_in.position.y - 8), "输入", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, INK)
		_canvas.draw_string(_font, Vector2(r_cmp.position.x + r_cmp.size.x * 0.40, r_cmp.position.y - 6), "计算", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, INK)
		_canvas.draw_string(_font, Vector2(r_out.position.x + r_out.size.x * 0.36, r_out.position.y - 8), "输出", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, INK)

	var box_specs := [
		["input", r_in, SLOT_BG],
		["compute", r_cmp, COMPUTE_BG],
		["output", r_out, SLOT_BG],
		["detect", r_det, DETECT_BG if detect_id == "temp_sensor" else SLOT_BG],
	]
	for sp in box_specs:
		var sname: String = sp[0]
		var rect: Rect2 = sp[1]
		var bg: Color = sp[2]
		_canvas.draw_rect(rect, bg, true)
		var border := GOLD if selected_slot == sname else INK
		var bw := 3.4 if selected_slot == sname else 1.5
		_canvas.draw_rect(rect, border, false, bw)
		var val_id := ""
		match sname:
			"input": val_id = input_id
			"compute": val_id = compute_id
			"output": val_id = output_id
			"detect": val_id = detect_id
		_draw_wrapped(rect, _label_for(sname, val_id), 13, INK if not val_id.is_empty() else UI.MUTED)

	# Forward arrows
	var mid_y := r_in.position.y + r_in.size.y * 0.5
	_draw_arrow(Vector2(r_in.end.x + 2, mid_y), Vector2(r_cmp.position.x - 3, mid_y), WIRE_MAIN, 3.0)
	_draw_arrow(Vector2(r_cmp.end.x + 2, mid_y), Vector2(r_out.position.x - 3, mid_y), WIRE_MAIN, 3.0)
	var temp_label_pos := Vector2(p_temp.x - 30, mid_y + 5)
	_draw_arrow(Vector2(r_out.end.x + 2, mid_y), Vector2(temp_label_pos.x - 4, mid_y), WIRE_MAIN, 3.0)
	if _font != null:
		_canvas.draw_string(_font, temp_label_pos, "食物温度", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, INK)

	# Feedback wires (dashed guide vs solid green arrow)
	var corner_r := Vector2(p_temp.x, p_dr.y)
	var corner_l := Vector2(p_ifb.x, p_dl.y)
	if edge_to_detect:
		_canvas.draw_line(p_temp, corner_r, WIRE_FB, 3.5, true)
		_draw_arrow(corner_r, p_dr + Vector2(3, 0), WIRE_FB, 3.5)
	else:
		_canvas.draw_dashed_line(p_temp, corner_r, Color(WIRE_MAIN, 0.45), 2.2, 6.0)
		_canvas.draw_dashed_line(corner_r, p_dr, Color(WIRE_MAIN, 0.45), 2.2, 6.0)

	if edge_to_input:
		_canvas.draw_line(p_dl, corner_l, WIRE_FB, 3.5, true)
		_draw_arrow(corner_l, p_ifb + Vector2(0, 3), WIRE_FB, 3.5)
		# Also draw a dashed cue arrow from detected data into Compute (matching textbook p.55)
		_draw_arrow(Vector2(p_ifb.x + 12, p_ifb.y - 4), Vector2(r_cmp.position.x - 3, r_cmp.position.y + r_cmp.size.y * 0.72), Color(WIRE_FB, 0.75), 2.2)
		if _font != null:
			_canvas.draw_string(_font, Vector2((p_dl.x + corner_l.x) * 0.5 - 16, p_dl.y - 8), "反馈", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, WIRE_FB)
			_canvas.draw_string(_font, Vector2(p_ifb.x + 14, p_ifb.y + 14), "检测到的温度数据", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, WIRE_FB)
	else:
		_canvas.draw_dashed_line(p_dl, corner_l, Color(WIRE_MAIN, 0.45), 2.2, 6.0)
		_canvas.draw_dashed_line(corner_l, p_ifb, Color(WIRE_MAIN, 0.45), 2.2, 6.0)

	# Large, unmistakable interactive ports
	for pname in ["temp_out", "detect_right", "detect_left", "input_fb"]:
		var pt: Vector2 = _port_points[pname]
		var active: bool = (selected_port == str(pname) or dragging_port == str(pname))
		var col: Color = GOLD if active else WIRE_MAIN
		_canvas.draw_circle(pt, 16.0 if active else 13.5, Color(col, 0.22))
		_canvas.draw_circle(pt, 11.5 if active else 9.5, col)
		_canvas.draw_circle(pt, 4.2, Color.WHITE)

	# Elastic drag wire
	if not dragging_port.is_empty() and _port_points.has(dragging_port):
		var start_pt: Vector2 = _port_points[dragging_port]
		_draw_arrow(start_pt, drag_mouse_pos, GOLD, 3.6)

	# Live temperature pill next to 食物温度
	if sim_has_result and _font != null:
		var t_col := WIRE_WARN if sim_error else WIRE_FB
		var badge_txt := "%d℃" % roundi(live_temp)
		if not sim_running:
			badge_txt += " 过热!" if sim_error else " 正常"
		_canvas.draw_string(_font, Vector2(p_temp.x - 32, mid_y - 14), badge_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, t_col)

	# Signal pulse ONLY while actively running — disappears cleanly at end so it never covers text!
	if sim_running:
		var path_pts: Array[Vector2] = [
			Vector2(r_in.position.x + r_in.size.x * 0.5, mid_y),
			Vector2(r_cmp.position.x + r_cmp.size.x * 0.5, mid_y),
			Vector2(r_out.position.x + r_out.size.x * 0.5, mid_y),
			p_temp,
		]
		if edge_to_detect:
			path_pts.append(corner_r)
			path_pts.append(Vector2(r_det.position.x + r_det.size.x * 0.5, p_dr.y))
		if edge_to_detect and edge_to_input:
			path_pts.append(corner_l)
			path_pts.append(p_ifb)
			path_pts.append(Vector2(r_cmp.position.x + r_cmp.size.x * 0.5, mid_y))
		var segs := path_pts.size() - 1
		if segs > 0:
			var t_total := sim_progress * float(segs)
			var si := mini(int(t_total), segs - 1)
			var frac := t_total - float(si)
			var pos := path_pts[si].lerp(path_pts[si + 1], frac)
			var ball_col := WIRE_WARN if sim_error else GOLD
			_canvas.draw_circle(pos, 12.0, Color(ball_col, 0.35))
			_canvas.draw_circle(pos, 7.0, ball_col)
			_canvas.draw_circle(pos, 3.0, Color.WHITE)
