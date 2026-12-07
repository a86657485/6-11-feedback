extends Control

signal finished(phase: int)

enum Phase { WASH, TIMER, PROBE }

const CANVAS := Vector2(360, 140)
const INK := Color("3e322d")
const CREAM := Color("f2ddb4")
const TAN := Color("ba9163")
const COPPER := Color("895b46")
const WINDOW := Color("263b39")
const WINDOW_LIT := Color("38554d")
const GOLD := Color("ffce81")
const TEAL := Color("6eab9b")
const SALMON := Color("da9477")

var _phase := Phase.WASH
var _progress := 0.0
var _reading := 0
var _motion: Tween


func _ready() -> void:
	custom_minimum_size = Vector2(0, 140)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()


func play(phase: Phase, reading: int = 0) -> void:
	if not is_inside_tree() or (_motion != null and _motion.is_running()):
		return
	_phase = phase
	_reading = reading
	_set_progress(0.0)
	show()
	var duration := 1.15
	if phase == Phase.TIMER:
		duration = 1.8
	elif phase == Phase.PROBE:
		duration = 0.85
	_motion = create_tween()
	_motion.tween_method(_set_progress, 0.0, 1.0, duration)
	_motion.finished.connect(func():
		if is_inside_tree():
			finished.emit(phase)
	, CONNECT_ONE_SHOT)


func _set_progress(value: float) -> void:
	_progress = value
	queue_redraw()


func _draw() -> void:
	var scale_factor := minf(size.x / CANVAS.x, size.y / CANVAS.y)
	if scale_factor <= 0.0:
		return
	var offset := ((size - CANVAS * scale_factor) * 0.5).floor()
	draw_set_transform(offset, 0.0, Vector2.ONE * scale_factor)
	draw_rect(Rect2(0, 0, 360, 140), Color("f4e4c7"))
	draw_rect(Rect2(0, 111, 360, 29), Color("d0a274"))
	draw_rect(Rect2(0, 111, 360, 3), Color("ac7e54"))
	match _phase:
		Phase.WASH: _draw_washer()
		Phase.TIMER: _draw_oven()
		Phase.PROBE: _draw_probe()


func _draw_washer() -> void:
	draw_rect(Rect2(119, 13, 122, 102), INK)
	draw_rect(Rect2(124, 17, 111, 92), CREAM)
	draw_rect(Rect2(124, 20, 111, 23), TAN)
	draw_rect(Rect2(134, 25, 31, 8), INK)
	for i in 3:
		var led := GOLD if _progress < 1.0 and i == int(floorf(_progress * 9)) % 3 else CREAM
		draw_rect(Rect2(194 + i * 9, 26, 5, 5), led)
	var center := Vector2(180, 75)
	_disc(center, 30, COPPER)
	_disc(center, 25, WINDOW)
	_disc(center, 21, WINDOW_LIT)
	var angle := floorf((1.0 - pow(1.0 - _progress, 2.0)) * 24.0) * TAU / 10.0
	for i in 4:
		var turn := angle + float(i) * TAU / 4.0
		var cloth := (center + Vector2(cos(turn) * 13, sin(turn) * 13)).round()
		if _progress >= 1.0:
			cloth = Vector2(164 + i * 9, 82 - i % 2 * 4)
		draw_rect(Rect2(cloth, Vector2(9, 8)), TEAL if i % 2 == 0 else CREAM)
	draw_rect(Rect2(163, 57, 13, 3), Color("c5d9c5"))


func _draw_oven() -> void:
	draw_rect(Rect2(70, 28, 220, 84), INK)
	draw_rect(Rect2(75, 33, 210, 74), CREAM)
	draw_rect(Rect2(84, 40, 134, 59), COPPER)
	draw_rect(Rect2(90, 45, 122, 48), Color("9f5838") if _progress < 1.0 else WINDOW)
	draw_rect(Rect2(98, 49, 102, 4), Color("ef9b61") if _progress < 1.0 else WINDOW_LIT)
	var tray_width := 45 + roundi(absf(cos(_progress * TAU * 2.0)) * 21.0)
	_draw_tray(Vector2(151 - tray_width / 2.0, 70), tray_width, 12)
	draw_rect(Rect2(224, 43, 54, 24), INK)
	var remaining := ceili((1.0 - _progress) * 3.0)
	_draw_digits(Vector2(229, 60), "00:0%d" % remaining, 15, GOLD)
	draw_rect(Rect2(226, 77, 13, 13), TAN)
	draw_rect(Rect2(258, 77, 13, 13), TEAL)


func _draw_probe() -> void:
	_draw_tray(Vector2(75, 73), 132, 35)
	var needle_x := roundf(lerpf(189.0, 144.0, _progress))
	draw_rect(Rect2(needle_x, 89, 234 - needle_x, 4), INK)
	draw_rect(Rect2(needle_x + 1, 90, 231 - needle_x, 1), CREAM)
	draw_rect(Rect2(222, 73, 76, 34), INK)
	draw_rect(Rect2(226, 77, 68, 26), COPPER)
	draw_rect(Rect2(233, 81, 55, 17), WINDOW)
	var reading := "%d ℃" % _reading if _progress >= 1.0 else "--"
	_draw_digits(Vector2(241, 94), reading, 13, GOLD)


func _draw_tray(origin: Vector2, width: float, height: float) -> void:
	draw_rect(Rect2(origin, Vector2(width, height)), INK)
	draw_rect(Rect2(origin + Vector2(3, 2), Vector2(width - 6, height - 4)), CREAM)
	var third := floorf((width - 10.0) / 3.0)
	var height_inside := height - 8.0
	draw_rect(Rect2(origin + Vector2(5, 4), Vector2(third, height_inside)), GOLD)
	draw_rect(Rect2(origin + Vector2(5 + third, 4), Vector2(third, height_inside)), SALMON)
	draw_rect(Rect2(origin + Vector2(5 + third * 2, 4), Vector2(third, height_inside)), TEAL)


func _disc(center: Vector2, radius: float, color: Color) -> void:
	var corner := roundf(radius * 0.52)
	var edge := PackedVector2Array([
		Vector2(-corner, -radius), Vector2(corner, -radius), Vector2(radius, -corner),
		Vector2(radius, corner), Vector2(corner, radius), Vector2(-corner, radius),
		Vector2(-radius, corner), Vector2(-radius, -corner),
	])
	for i in edge.size():
		edge[i] += center
	draw_colored_polygon(edge, color)


func _draw_digits(origin: Vector2, text: String, font_size: int, color: Color) -> void:
	draw_string(get_theme_default_font(), origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
