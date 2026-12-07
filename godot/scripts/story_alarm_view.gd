extends Control

signal rung

const UI := preload("res://scripts/ui_style.gd")

var _clock_time := 0.0
var _motion: Tween
var _sound: AudioStreamPlayer


func _ready() -> void:
	custom_minimum_size.y = 86
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)
	_sound = AudioStreamPlayer.new()
	_sound.volume_db = -22
	add_child(_sound)


func ring() -> void:
	if _motion != null:
		return
	if _sound.stream == null:
		_sound.stream = _chime()
	_sound.play()
	_motion = create_tween()
	_motion.tween_method(_animate, 0.0, 0.70, 0.70)
	_motion.finished.connect(func():
		_motion = null
		_clock_time = 0.0
		queue_redraw()
		rung.emit()
	)


func _animate(value: float) -> void:
	_clock_time = value
	queue_redraw()


func _draw() -> void:
	var center := Vector2(size.x * 0.5, 47)
	if _motion != null:
		center.x += sin(_clock_time * 77.0) * (1.0 - _clock_time / 0.7) * 6.0
		for side in [-1, 1]:
			var angle := 0.0 if side == 1 else PI
			draw_arc(center, 44, angle - 0.54, angle + 0.54, 10, Color("bb7742"), 3, true)
			draw_arc(center, 53, angle - 0.40, angle + 0.40, 10, Color("d5aa63"), 2, true)
	draw_line(center + Vector2(-19, 22), center + Vector2(-25, 31), UI.FOREST, 4, true)
	draw_line(center + Vector2(19, 22), center + Vector2(25, 31), UI.FOREST, 4, true)
	draw_circle(center + Vector2(-22, -23), 9, Color("bb7742"), true, -1, true)
	draw_circle(center + Vector2(22, -23), 9, Color("bb7742"), true, -1, true)
	draw_circle(center, 31, UI.FOREST, true, -1, true)
	draw_circle(center, 27, UI.PAPER, true, -1, true)
	draw_line(center, center + Vector2(-9, -13), UI.FOREST, 3, true)
	draw_line(center, center + Vector2(16, 0), UI.TEAL, 3, true)
	draw_circle(center, 3, Color("bb7742"), true, -1, true)


func _chime() -> AudioStreamWAV:
	var beep := AudioStreamWAV.new()
	beep.format = AudioStreamWAV.FORMAT_16_BITS
	beep.mix_rate = 22050
	var data := PackedByteArray()
	data.resize(14332)
	for frame in range(data.size() / 2):
		var seconds := float(frame) / beep.mix_rate
		var pulse := fmod(seconds, 0.23)
		var fade := maxf(0.0, 1.0 - pulse / 0.14)
		var value := sin(TAU * 840.0 * seconds) * fade * minf(1.0, pulse * 90.0)
		data.encode_s16(frame * 2, roundi(value * 9000.0))
	beep.data = data
	return beep
