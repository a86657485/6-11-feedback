extends Control

signal reading_changed(level: int)
signal pour_finished(level: int)

const BASE_SIZE := Vector2(328, 222)
const GLASS_X := 142.0
const GLASS_TOP := 66.0
const GLASS_BOTTOM := 180.0
const GLASS_RIM := 55.0
const GLASS_BASE := 39.0
const TEAL := Color("22685d")
const MILK := Color("f4dfa7")
const WHITE := Color("fff8e3")

var _level := 24.0
var _reading := 24
var _target := 60
var _pour_phase := 0.0
var _pour_from := 24.0
var _pour_target := 24
var _pour_tween: Tween
var _holding_pour: bool = false
var _bench_style := StyleBoxFlat.new()


func _ready() -> void:
	custom_minimum_size = BASE_SIZE
	mouse_filter = MOUSE_FILTER_IGNORE
	_bench_style.bg_color = Color("f0e4cb")
	_bench_style.border_color = Color("cfbea0")
	_bench_style.set_border_width_all(1)
	_bench_style.set_corner_radius_all(11)
	resized.connect(queue_redraw)


func configure(initial_level: int, target: int) -> void:
	_target = target
	_reading = initial_level
	accessibility_name = "杯中液面 %d 格，标线 %d 格" % [_reading, _target]
	_update_level(float(initial_level))


func pour_to(level: int) -> bool:
	if _pour_tween or not is_inside_tree() or level <= _reading or level > 100:
		return false
	_pour_from = _level
	_pour_target = level
	_pour_tween = create_tween()
	_pour_tween.tween_method(_animate_pour, 0.0, 1.0, 0.94)
	_pour_tween.finished.connect(_finish_pour)
	return true


func set_holding_pour(active: bool) -> void:
	if _holding_pour == active:
		return
	_holding_pour = active
	if active:
		_pour_phase = 0.48
	else:
		_pour_phase = 0.0
		pour_finished.emit(roundi(_level))
	queue_redraw()


func _process(delta: float) -> void:
	if not _holding_pour:
		return
	var next_lvl := minf(98.0, _level + delta * 28.0)
	_pour_phase = 0.45 + sin(Time.get_ticks_msec() * 0.015) * 0.05
	_update_level(next_lvl)
	if next_lvl >= 98.0:
		set_holding_pour(false)


func _animate_pour(progress: float) -> void:
	_pour_phase = progress
	var fill_fraction := smoothstep(0.18, 0.79, progress)
	_update_level(lerpf(_pour_from, _pour_target, fill_fraction))


func _finish_pour() -> void:
	_pour_tween = null
	_pour_phase = 0.0
	_update_level(float(_pour_target))
	pour_finished.emit(_pour_target)


func _update_level(level: float) -> void:
	_level = level
	var measured := roundi(level)
	if measured != _reading:
		_reading = measured
		accessibility_name = "杯中液面 %d 格，标线 %d 格" % [_reading, _target]
		reading_changed.emit(_reading)
	queue_redraw()


func _draw() -> void:
	var scale_factor := minf(size.x / BASE_SIZE.x, size.y / BASE_SIZE.y)
	if scale_factor <= 0.0:
		return
	var inset := (size - BASE_SIZE * scale_factor) * 0.5
	draw_set_transform(inset, 0.0, Vector2.ONE * scale_factor)
	_draw_bench()
	_draw_glass()
	_draw_carton()


func _draw_bench() -> void:
	draw_style_box(_bench_style, Rect2(Vector2.ZERO, BASE_SIZE))
	draw_rect(Rect2(10, 183, 308, 22), Color("cfaa74"))
	draw_rect(Rect2(10, 183, 308, 3), Color("e5c993"))
	draw_rect(Rect2(10, 201, 308, 4), Color("aa8057"))
	_ellipse(Vector2(GLASS_X + 6, 188), Vector2(61, 9), Color(0.37, 0.26, 0.18, 0.23))


func _draw_glass() -> void:
	var surface_y := _surface_height(_level)
	var surface_radius := lerpf(GLASS_BASE, GLASS_RIM - 3.0, _level / 100.0)
	var body := [
		Vector2(GLASS_X - GLASS_RIM, GLASS_TOP), Vector2(GLASS_X + GLASS_RIM, GLASS_TOP),
		Vector2(GLASS_X + GLASS_BASE, GLASS_BOTTOM), Vector2(GLASS_X - GLASS_BASE, GLASS_BOTTOM),
	]
	_polygon(body, Color(0.67, 0.81, 0.77, 0.33))
	_ellipse(Vector2(GLASS_X, GLASS_BOTTOM), Vector2(GLASS_BASE, 8), Color("adc7af"))
	_polygon([
		Vector2(GLASS_X - surface_radius, surface_y), Vector2(GLASS_X + surface_radius, surface_y),
		Vector2(GLASS_X + GLASS_BASE - 2.0, GLASS_BOTTOM), Vector2(GLASS_X - GLASS_BASE + 2.0, GLASS_BOTTOM),
	], MILK)
	_ellipse(Vector2(GLASS_X, GLASS_BOTTOM), Vector2(GLASS_BASE - 2.0, 6.5), Color("ebcc8e"))
	_ellipse(Vector2(GLASS_X, surface_y), Vector2(surface_radius, 7.5), WHITE)
	_arc(Vector2(GLASS_X, surface_y), Vector2(surface_radius - 1.0, 7.5), 0.0, PI, Color("c99559"), 1.7)
	_ellipse(Vector2(GLASS_X, GLASS_TOP), Vector2(GLASS_RIM, 10), Color(0.86, 0.93, 0.83, 0.37))
	_arc(Vector2(GLASS_X, GLASS_TOP), Vector2(GLASS_RIM, 10), 0.0, TAU, TEAL, 2.0)
	_arc(Vector2(GLASS_X, GLASS_BOTTOM), Vector2(GLASS_BASE, 8), 0.0, PI, TEAL, 2.2)
	draw_line(body[0], body[3], TEAL, 2.2, true)
	draw_line(body[1], body[2], TEAL, 2.2, true)
	draw_line(Vector2(103, 81), Vector2(113, 159), Color(1.0, 0.99, 0.91, 0.6), 3.0, true)
	_draw_scale()


func _draw_scale() -> void:
	for graduation in [20, 40, 80]:
		var y := _surface_height(graduation)
		draw_line(Vector2(172, y), Vector2(185, y), Color("789789"), 1.5, true)
	var mark := _surface_height(_target)
	if absf(mark - _surface_height(_level)) < 3.0:
		draw_line(Vector2(99, mark), Vector2(189, mark), Color("58977d"), 5, true)
	for index in range(9):
		var start := 102.0 + index * 9.0
		draw_line(Vector2(start, mark), Vector2(start + 5, mark), TEAL, 2, true)
	draw_line(Vector2(190, mark), Vector2(224, mark), TEAL, 2.0, true)
	draw_string(get_theme_default_font(), Vector2(224, mark + 5), str(_target), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, TEAL)


func _draw_carton() -> void:
	var tilt_amount := smoothstep(0.0, 0.20, _pour_phase) * (1.0 - smoothstep(0.77, 1.0, _pour_phase))
	var center := Vector2(277, 115).lerp(Vector2(214, 53), tilt_amount)
	var tilt := -tilt_amount * 0.54
	var flow := smoothstep(0.16, 0.28, _pour_phase) * (1.0 - smoothstep(0.70, 0.81, _pour_phase))
	if flow > 0.01:
		var spout := center + Vector2(-19, -27).rotated(tilt)
		var spill := Vector2(GLASS_X + 12, _surface_height(_level) - 3)
		var trace := PackedVector2Array([spout, Vector2(175, 68), Vector2(157, 94), spill])
		draw_polyline(trace, Color(0.97, 0.90, 0.66, flow * 0.7), 5.0, true)
		_arc(spill, Vector2(10.0 + flow * 7.0, 3.2), 0.0, TAU, Color(0.81, 0.63, 0.36, flow * 0.52), 1.25)
	var front := [Vector2(-17, -25), Vector2(16, -25), Vector2(16, 30), Vector2(-17, 30)]
	_carton_shape(front, center, tilt, Color("8eb5a1"))
	_carton_shape([Vector2(16, -25), Vector2(25, -20), Vector2(25, 25), Vector2(16, 30)], center, tilt, Color("608b78"))
	_carton_shape([Vector2(-20, -25), Vector2(-10, -35), Vector2(13, -35), Vector2(17, -25)], center, tilt, Color("cfdebb"))
	_carton_shape([Vector2(-23, -28), Vector2(-15, -31), Vector2(-12, -25), Vector2(-19, -24)], center, tilt, Color("527767"))
	_carton_shape([Vector2(-13, -5), Vector2(11, -5), Vector2(11, 13), Vector2(-13, 13)], center, tilt, Color("efdbad"))
	_carton_shape([Vector2(-3, -1), Vector2(2, 4), Vector2(2, 8), Vector2(-5, 8), Vector2(-5, 4)], center, tilt, Color("ffefd1"))


func _carton_shape(points: Array, center: Vector2, angle: float, tint: Color) -> void:
	var vertices := PackedVector2Array()
	for point in points:
		vertices.append(center + (point as Vector2).rotated(angle))
	draw_colored_polygon(vertices, tint)
	vertices.append(vertices[0])
	draw_polyline(vertices, Color("527767"), 1.15, true)


func _surface_height(level: float) -> float:
	return lerpf(GLASS_BOTTOM, GLASS_TOP + 5, level / 100.0)


func _ellipse(center: Vector2, radii: Vector2, tint: Color) -> void:
	var points := _arc_points(center, radii, 0, TAU, 24)
	points.remove_at(points.size() - 1)
	draw_colored_polygon(points, tint)


func _arc(center: Vector2, radii: Vector2, start: float, end: float, tint: Color, width: float) -> void:
	draw_polyline(_arc_points(center, radii, start, end, 24), tint, width, true)


func _arc_points(center: Vector2, radii: Vector2, start: float, end: float, segments: int) -> PackedVector2Array:
	var points := PackedVector2Array()
	for index in range(segments + 1):
		var angle := lerpf(start, end, float(index) / segments)
		points.append(center + Vector2(cos(angle), sin(angle)) * radii)
	return points


func _polygon(points: Array, tint: Color) -> void:
	draw_colored_polygon(PackedVector2Array(points), tint)
