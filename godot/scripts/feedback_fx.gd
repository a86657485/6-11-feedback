extends RefCounted
## Lightweight Win7-safe celebration (confetti + shockwave + fanfare) and error guidance (shake + flash + modal) engine.

const UI := preload("res://scripts/ui_style.gd")


class ConfettiLayer extends Control:
	var _particles: Array = []
	var _rings: Array = []
	var _time: float = 0.0
	var _palette := [
		Color("ffcd56"), Color("2ec492"), Color("ff7b54"),
		Color("4ea8de"), Color("f4a261"), Color("fff4c2"),
	]

	func _ready() -> void:
		set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		var center := Vector2(640.0, 320.0)
		for i in range(64):
			var ang := rng.randf_range(0.0, TAU)
			var spd := rng.randf_range(160.0, 560.0)
			_particles.append({
				"pos": center + Vector2(rng.randf_range(-40, 40), rng.randf_range(-20, 20)),
				"vel": Vector2(cos(ang) * spd, sin(ang) * spd - rng.randf_range(120.0, 260.0)),
				"size": rng.randf_range(6.0, 12.0),
				"rot": rng.randf_range(0.0, TAU),
				"vrot": rng.randf_range(-8.0, 8.0),
				"col": _palette[i % _palette.size()],
				"shape": i % 3,
			})
		_rings = [
			{"delay": 0.0, "col": Color("ffcd56")},
			{"delay": 0.14, "col": Color("2ec492")},
			{"delay": 0.28, "col": Color("fff4c2")},
		]

	func _process(delta: float) -> void:
		_time += delta
		var center := size * 0.5
		if _time < delta * 1.5 and size.x > 10.0:
			for p in _particles:
				p["pos"] = center + (p["pos"] - Vector2(640.0, 320.0))
		for p in _particles:
			p["vel"] = p["vel"] + Vector2(0.0, 420.0 * delta)
			p["vel"] = p["vel"] * (1.0 - minf(0.45 * delta, 0.2))
			p["pos"] = p["pos"] + p["vel"] * delta
			p["rot"] = float(p["rot"]) + float(p["vrot"]) * delta
		queue_redraw()

	func _draw() -> void:
		var center := size * 0.5
		for r in _rings:
			var age := _time - float(r["delay"])
			if age > 0.0 and age < 0.95:
				var frac := age / 0.95
				var rad := lerpf(36.0, minf(size.x, size.y) * 0.52, 1.0 - pow(1.0 - frac, 3.0))
				var alpha := (1.0 - frac) * 0.65
				draw_arc(center, rad, 0.0, TAU, 48, Color(r["col"], alpha), lerpf(10.0, 2.0, frac), true)
		var fade := clampf(1.0 - maxf(0.0, _time - 2.6) / 1.4, 0.0, 1.0)
		if fade <= 0.01:
			return
		for p in _particles:
			var pos: Vector2 = p["pos"]
			var sz: float = p["size"]
			var col := Color(p["col"], fade)
			var sh: int = p["shape"]
			if sh == 0:
				var a: float = p["rot"]
				var dx := Vector2(cos(a), sin(a)) * sz * 0.65
				var dy := Vector2(-sin(a), cos(a)) * sz * 0.35
				draw_colored_polygon(PackedVector2Array([
					pos - dx - dy, pos + dx - dy, pos + dx + dy, pos - dx + dy
				]), col)
			elif sh == 1:
				draw_circle(pos, sz * 0.42, col)
			else:
				var pts := PackedVector2Array()
				for k in range(8):
					var rr := sz * 0.65 if k % 2 == 0 else sz * 0.25
					var aa := float(p["rot"]) + float(k) * TAU / 8.0
					pts.append(pos + Vector2(cos(aa), sin(aa)) * rr)
				draw_colored_polygon(pts, col)


static func _make_wav(notes: Array, step_sec: float, amp: float = 8500.0) -> AudioStreamWAV:
	var rate := 22050
	var total_frames := int(rate * (notes.size() * step_sec + 0.16))
	var data := PackedByteArray()
	data.resize(total_frames * 2)
	for f in range(total_frames):
		var t := float(f) / float(rate)
		var sample := 0.0
		for i in range(notes.size()):
			var start := float(i) * step_sec
			var dt := t - start
			if dt >= 0.0 and dt < step_sec + 0.14:
				var env := minf(1.0, dt * 45.0) * maxf(0.0, 1.0 - dt / (step_sec + 0.14))
				var freq := float(notes[i])
				sample += (sin(TAU * freq * dt) + 0.28 * sin(TAU * freq * 2.0 * dt)) * env
		data.encode_s16(f * 2, clampi(roundi(sample * amp), -32000, 32000))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	return wav


static func play_fanfare(host: Node) -> void:
	if not is_instance_valid(host) or not host.is_inside_tree():
		return
	var p := AudioStreamPlayer.new()
	p.volume_db = -10.0
	p.stream = _make_wav([523.25, 659.25, 783.99, 1046.5], 0.10, 7600.0)
	host.add_child(p)
	p.finished.connect(func(): p.queue_free())
	p.play()


static func play_chime_ok(host: Node) -> void:
	if not is_instance_valid(host) or not host.is_inside_tree():
		return
	var p := AudioStreamPlayer.new()
	p.volume_db = -12.0
	p.stream = _make_wav([587.33, 880.0], 0.09, 6800.0)
	host.add_child(p)
	p.finished.connect(func(): p.queue_free())
	p.play()


static func play_error_tone(host: Node) -> void:
	if not is_instance_valid(host) or not host.is_inside_tree():
		return
	var p := AudioStreamPlayer.new()
	p.volume_db = -12.0
	p.stream = _make_wav([311.13, 246.94], 0.13, 7200.0)
	host.add_child(p)
	p.finished.connect(func(): p.queue_free())
	p.play()


static func shake(ctrl: Control, intensity: float = 12.0) -> void:
	if ctrl == null or not is_instance_valid(ctrl) or not ctrl.is_inside_tree():
		return
	var orig_x := ctrl.position.x
	var orig_mod := ctrl.modulate
	var tw := ctrl.create_tween()
	tw.tween_property(ctrl, "modulate", Color(1.0, 0.84, 0.80, 1.0), 0.06)
	for offset in [intensity, -intensity, intensity * 0.75, -intensity * 0.75, intensity * 0.4, 0.0]:
		tw.tween_property(ctrl, "position:x", orig_x + offset, 0.045)
	tw.tween_property(ctrl, "modulate", orig_mod, 0.12)


static func celebrate(host: Control, title_text: String, badge_text: String, takeaway: String, button_text: String, on_continue: Callable) -> void:
	if host == null or not is_instance_valid(host):
		on_continue.call()
		return
	play_fanfare(host)
	var mask := ColorRect.new()
	mask.name = "CelebrateMask"
	mask.color = Color(0.06, 0.14, 0.12, 0.76)
	mask.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mask.mouse_filter = Control.MOUSE_FILTER_STOP
	host.add_child(mask)

	var confetti := ConfettiLayer.new()
	mask.add_child(confetti)

	var card := PanelContainer.new()
	card.name = "CelebrateCard"
	var card_style := UI.box(UI.PAPER, UI.GOLD, 18, Vector2(28, 22))
	card_style.set_border_width_all(4)
	card.add_theme_stylebox_override("panel", card_style)
	var w := 640.0
	var h := 356.0
	card.anchor_left = 0.5
	card.anchor_top = 0.5
	card.anchor_right = 0.5
	card.anchor_bottom = 0.5
	card.offset_left = -w * 0.5
	card.offset_top = -h * 0.5
	card.offset_right = w * 0.5
	card.offset_bottom = h * 0.5
	card.pivot_offset = Vector2(w * 0.5, h * 0.5)
	mask.add_child(card)

	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 12)
	card.add_child(col)

	var badge := PanelContainer.new()
	badge.add_theme_stylebox_override("panel", UI.box(UI.FOREST, UI.GOLD, 14, Vector2(18, 6)))
	badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(badge)
	var badge_lbl := Label.new()
	badge_lbl.text = badge_text
	badge_lbl.add_theme_font_size_override("font_size", 18)
	badge_lbl.add_theme_color_override("font_color", UI.GOLD)
	badge.add_child(badge_lbl)

	var head := Label.new()
	head.text = title_text
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	head.add_theme_font_size_override("font_size", 30)
	head.add_theme_color_override("font_color", UI.TEAL)
	col.add_child(head)

	var take_box := PanelContainer.new()
	take_box.add_theme_stylebox_override("panel", UI.box(Color("e6f5ee"), UI.TEAL, 12, Vector2(18, 12)))
	col.add_child(take_box)
	var take_lbl := Label.new()
	take_lbl.text = takeaway
	take_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	take_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	take_lbl.add_theme_font_size_override("font_size", 18)
	take_lbl.add_theme_color_override("font_color", UI.INK)
	take_box.add_child(take_lbl)

	var go := Button.new()
	go.text = button_text
	go.custom_minimum_size = Vector2(280, 48)
	go.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	UI.emphasize(go)
	go.pressed.connect(func():
		mask.queue_free()
		on_continue.call()
	)
	col.add_child(go)

	card.scale = Vector2(0.72, 0.72)
	card.modulate = Color(1, 1, 1, 0)
	var tw := card.create_tween().set_parallel(true)
	tw.tween_property(card, "scale", Vector2.ONE, 0.36).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(card, "modulate", Color(1, 1, 1, 1), 0.22)
	go.grab_focus()


static func guide_error(host: Control, shake_target: Control, title_text: String, reason: String, guide_tip: String, on_fix: Callable = Callable()) -> void:
	if host == null or not is_instance_valid(host):
		return
	play_error_tone(host)
	if shake_target != null:
		shake(shake_target, 11.0)
	var old := host.get_node_or_null("ErrorGuideMask")
	if old != null:
		old.queue_free()
	var mask := ColorRect.new()
	mask.name = "ErrorGuideMask"
	mask.color = Color(0.16, 0.07, 0.05, 0.62)
	mask.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mask.mouse_filter = Control.MOUSE_FILTER_STOP
	host.add_child(mask)

	var card := PanelContainer.new()
	var style := UI.box(UI.PAPER, UI.WARN, 16, Vector2(24, 18))
	style.set_border_width_all(3)
	card.add_theme_stylebox_override("panel", style)
	var w := 580.0
	var h := 312.0
	card.anchor_left = 0.5
	card.anchor_top = 0.5
	card.anchor_right = 0.5
	card.anchor_bottom = 0.5
	card.offset_left = -w * 0.5
	card.offset_top = -h * 0.5
	card.offset_right = w * 0.5
	card.offset_bottom = h * 0.5
	card.pivot_offset = Vector2(w * 0.5, h * 0.5)
	mask.add_child(card)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	card.add_child(col)

	var top := HBoxContainer.new()
	col.add_child(top)
	var head := Label.new()
	head.text = "！ " + title_text
	head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_theme_font_size_override("font_size", 24)
	head.add_theme_color_override("font_color", UI.WARN)
	top.add_child(head)
	var close_x := Button.new()
	close_x.text = "×"
	close_x.custom_minimum_size = Vector2(36, 34)
	close_x.pressed.connect(func():
		mask.queue_free()
		if on_fix.is_valid():
			on_fix.call()
	)
	top.add_child(close_x)

	var reason_box := PanelContainer.new()
	reason_box.add_theme_stylebox_override("panel", UI.box(UI.WARN_BG, Color("e6a094"), 10, Vector2(14, 10)))
	col.add_child(reason_box)
	var r_lbl := Label.new()
	r_lbl.text = reason
	r_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r_lbl.add_theme_font_size_override("font_size", 17)
	r_lbl.add_theme_color_override("font_color", Color("6b2319"))
	reason_box.add_child(r_lbl)

	var tip_box := PanelContainer.new()
	tip_box.add_theme_stylebox_override("panel", UI.box(Color("edf7f2"), UI.TEAL, 10, Vector2(14, 10)))
	col.add_child(tip_box)
	var t_lbl := Label.new()
	t_lbl.text = "修正方向：" + guide_tip
	t_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t_lbl.add_theme_font_size_override("font_size", 17)
	t_lbl.add_theme_color_override("font_color", UI.INK)
	tip_box.add_child(t_lbl)

	var fix_btn := Button.new()
	fix_btn.text = "知道了，马上去修改"
	fix_btn.custom_minimum_size = Vector2(220, 44)
	fix_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	UI.warn_button(fix_btn)
	fix_btn.pressed.connect(func():
		mask.queue_free()
		if on_fix.is_valid():
			on_fix.call()
	)
	col.add_child(fix_btn)

	# Pop + slight shake for clear visual notice
	var orig_left := card.offset_left
	var tw := card.create_tween()
	tw.tween_property(card, "offset_left", orig_left + 10.0, 0.045)
	tw.tween_property(card, "offset_left", orig_left - 10.0, 0.045)
	tw.tween_property(card, "offset_left", orig_left + 6.0, 0.045)
	tw.tween_property(card, "offset_left", orig_left, 0.045)
	fix_btn.grab_focus()
