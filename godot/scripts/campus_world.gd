extends Control
## The campus uses the locked illustration as its world coordinate system.

signal interact_requested(id: String)

const MAP_ART = preload("res://assets/locked/MB-01.png")
const PLAYER_SHEET = preload("res://assets/locked/CHAR-player.png")
const CHEN_NPC = preload("res://assets/placeholders/CHAR-drink-front.png")
const CHEN_ANCHOR := Vector2(0.115, 0.78)
const FLOOR := [
	Vector2(0.10, 0.85), Vector2(0.25, 0.76), Vector2(0.45, 0.72),
	Vector2(0.85, 0.70), Vector2(0.95, 0.75), Vector2(0.89, 0.91),
	Vector2(0.73, 0.94), Vector2(0.16, 0.94),
]
const PLAYER_VIEWS := {
	"down": Rect2(99, 621, 200, 575),
	"up": Rect2(399, 621, 194, 575),
	"left": Rect2(693, 621, 164, 575),
	"right": Rect2(963, 621, 162, 575),
}
const WALK_SPEED := 365.0
const DEFAULT_SPAWN := Vector2(0.46, 0.91)
const GUIDE := Color("ffcf74")
const MINT := Color("8fe1be")
const INK := Color("172e2d")

static var _player_frames: Dictionary = {}

var _entries: Array = []
var _next_id := ""
var _place := DEFAULT_SPAWN
var _destination := DEFAULT_SPAWN
var _travel_id := ""
var _walking_to_point := false
var _nearby_id := ""
var _facing := ""
var _is_walking := false
var _gait := 0.0
var _picture := Rect2()
var _floor := PackedVector2Array(FLOOR)
var _cards: Dictionary = {}
var _npc_chen: TextureRect
var _npc_chen_tag: Label
var _sprite: TextureRect
var _interact: Button
var _player_tag: Label


func configure(entries: Array, next_id: String, arrival_id: String = "") -> void:
	_entries = entries
	_next_id = next_id
	var previous := _entry(arrival_id)
	if not previous.is_empty():
		_place = _floor_point(previous["anchor"] + Vector2(0, 0.048))
	_destination = _place
	if is_node_ready():
		_build_stops()


func _ready() -> void:
	name = "CampusWorld"
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	clip_contents = true
	resized.connect(_layout)
	_build_stops()


func travel_to(id: String) -> void:
	var stop := _entry(id)
	if stop.is_empty():
		return
	if _nearby_id == id and not _walking_to_point:
		_interact_with_nearby()
		return
	_travel_id = id
	_destination = _floor_point(stop["anchor"])
	_walking_to_point = true
	_update_nearby()


func _build_stops() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_cards.clear()
	_nearby_id = ""

	_npc_chen = TextureRect.new()
	_npc_chen.name = "NpcChen"
	_npc_chen.texture = CHEN_NPC
	_npc_chen.mouse_filter = MOUSE_FILTER_IGNORE
	_npc_chen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_npc_chen.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	add_child(_npc_chen)
	_npc_chen_tag = _label("陈老师", 13, Color("fff8e7"))
	_npc_chen_tag.name = "NpcChenTag"
	var chen_tag_style := _box(Color("193732"), GUIDE)
	chen_tag_style.content_margin_top = 0
	chen_tag_style.content_margin_bottom = 0
	_npc_chen_tag.add_theme_stylebox_override("normal", chen_tag_style)
	add_child(_npc_chen_tag)

	_sprite = TextureRect.new()
	_sprite.name = "PlayerSprite"
	_sprite.mouse_filter = MOUSE_FILTER_IGNORE
	_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_sprite.stretch_mode = TextureRect.STRETCH_SCALE
	add_child(_sprite)
	_facing = ""
	_face("down")
	_player_tag = _label("我", 14, Color("efffff"))
	_player_tag.name = "PlayerTag"
	var tag_style := _box(Color("165457"), Color("8fe1be"))
	tag_style.content_margin_top = 0
	tag_style.content_margin_bottom = 0
	_player_tag.add_theme_stylebox_override("normal", tag_style)
	add_child(_player_tag)

	for stop in _entries:
		var id := str(stop["id"])
		var guided := id == _next_id
		var unlocked := bool(stop["unlocked"])
		var accent := GUIDE if guided else (MINT if unlocked else Color("ced8d0"))
		var fill := Color("163b3c") if unlocked else Color("364643")
		var card := Button.new()
		card.name = "Hotspot_" + id
		card.focus_mode = Control.FOCUS_NONE
		card.accessibility_name = "%s，%s" % [stop["title"], stop["status"]]
		card.add_theme_stylebox_override("normal", _box(fill, accent))
		card.add_theme_stylebox_override("hover", _box(fill.lightened(0.12), accent))
		card.add_theme_stylebox_override("pressed", _box(fill.darkened(0.13), accent))
		card.pressed.connect(travel_to.bind(id))
		var text_box := VBoxContainer.new()
		text_box.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		text_box.mouse_filter = MOUSE_FILTER_IGNORE
		text_box.alignment = BoxContainer.ALIGNMENT_CENTER
		text_box.add_theme_constant_override("separation", 0)
		card.add_child(text_box)
		text_box.add_child(_label(str(stop["title"]), 17, Color("fff8e7")))
		text_box.add_child(_label(str(stop["status"]), 13, accent))
		add_child(card)
		_cards[id] = card

	_interact = Button.new()
	_interact.name = "NearbyInteract"
	_interact.focus_mode = Control.FOCUS_NONE
	_interact.add_theme_font_size_override("font_size", 17)
	for state in ["font_color", "font_hover_color", "font_pressed_color"]:
		_interact.add_theme_color_override(state, INK)
	_interact.add_theme_stylebox_override("normal", _box(Color("ffe7ae"), Color("9a6c24")))
	_interact.add_theme_stylebox_override("hover", _box(Color("fff3d2"), Color("9a6c24")))
	_interact.add_theme_stylebox_override("pressed", _box(Color("f4c96d"), Color("9a6c24")))
	_interact.pressed.connect(_interact_with_nearby)
	add_child(_interact)
	_interact.hide()
	_layout()


func _layout() -> void:
	if size.x <= 0.0 or size.y <= 0.0 or _sprite == null:
		return
	var aspect := float(MAP_ART.get_width()) / MAP_ART.get_height()
	# Cover ordinary laptop/4:3 stages while keeping all stops visible at narrow ratios.
	var art_width := clampf(size.y * aspect, size.x, size.x * 1.20)
	var art_height := art_width / aspect
	var top := (size.y - art_height) * 0.5
	if art_height > size.y:
		top = clampf(minf(top, size.y - 54.0 - art_height * 0.91), size.y - art_height, 0.0)
	_picture = Rect2(Vector2((size.x - art_width) * 0.5, top), Vector2(art_width, art_height))
	for stop in _entries:
		var card: Button = _cards[str(stop["id"])]
		var ground := _screen_point(stop["anchor"])
		card.size = Vector2(142, 54)
		var above := ground.y + 70.0 > size.y
		card.position = Vector2(clampf(ground.x - 71.0, 16.0, maxf(16.0, size.x - 160.0)),
			clampf(ground.y - 66.0 if above else ground.y + 12.0, 16.0, maxf(16.0, size.y - 68.0)))
	_update_sprite()
	_update_nearby()
	queue_redraw()


func _process(delta: float) -> void:
	if not is_visible_in_tree() or _picture.size == Vector2.ZERO:
		return
	var keyboard := Vector2(
		float(_key_down(KEY_D, KEY_RIGHT)) - float(_key_down(KEY_A, KEY_LEFT)),
		float(_key_down(KEY_S, KEY_DOWN)) - float(_key_down(KEY_W, KEY_UP))
	).normalized()
	if keyboard == Vector2.ZERO and not _walking_to_point and not _is_walking:
		return
	var current := _screen_point(_place)
	var next_position := current
	if keyboard != Vector2.ZERO:
		_walking_to_point = false
		_travel_id = ""
		next_position += keyboard * WALK_SPEED * delta
	elif _walking_to_point:
		var goal := _screen_point(_destination)
		next_position = current.move_toward(goal, WALK_SPEED * delta)
		if next_position.distance_squared_to(goal) < 0.01:
			_walking_to_point = false
	next_position.x = clampf(next_position.x, 22.0, maxf(22.0, size.x - 22.0))
	var old_place := _place
	_place = _floor_point((next_position - _picture.position) / _picture.size)
	var movement := (_place - old_place) * _picture.size
	_is_walking = movement.length_squared() > 0.01
	if _is_walking:
		if absf(movement.x) > absf(movement.y):
			_face("right" if movement.x > 0.0 else "left")
		else:
			_face("down" if movement.y > 0.0 else "up")
		_gait += delta * 22.0
	_update_sprite()
	_update_nearby()
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if _picture.size == Vector2.ZERO:
			return
		_travel_id = ""
		_destination = _floor_point((event.position - _picture.position) / _picture.size)
		_walking_to_point = true
		accept_event()


func _unhandled_key_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event is InputEventKey and event.pressed and not event.echo:
		if (event.physical_keycode == KEY_E or event.keycode == KEY_E) and not _nearby_id.is_empty():
			get_viewport().set_input_as_handled()
			_interact_with_nearby()


func _key_down(letter: Key, arrow: Key) -> bool:
	return Input.is_physical_key_pressed(letter) or Input.is_key_pressed(arrow)


func _update_nearby() -> void:
	var player := _screen_point(_place)
	var closest := 102.0
	var nearby := ""
	for stop in _entries:
		var id := str(stop["id"])
		if _walking_to_point and not _travel_id.is_empty() and id != _travel_id:
			continue
		var distance := player.distance_to(_screen_point(stop["anchor"]))
		if distance < closest:
			closest = distance
			nearby = id
	if nearby.is_empty() and not _walking_to_point and not _travel_id.is_empty():
		var target_stop := _entry(_travel_id)
		if not target_stop.is_empty() and player.distance_to(_screen_point(target_stop["anchor"])) < 145.0:
			nearby = _travel_id
	var last := _nearby_id
	_nearby_id = nearby
	_interact.visible = not nearby.is_empty()
	if nearby.is_empty():
		return
	if nearby != last:
		_interact.text = "进入%s  [E]" % _entry(nearby)["title"]
		_interact.size = Vector2(176, 44)
	var stop_at := _screen_point(_entry(nearby)["anchor"])
	var x_shift := 62.0 if nearby == "station1" else 0.0
	var x := clampf(stop_at.x - _interact.size.x * 0.5 + x_shift, 16.0, maxf(16.0, size.x - _interact.size.x - 16.0))
	var y_offset := 228.0 if nearby == "station1" else 196.0
	_interact.position = Vector2(x, clampf(stop_at.y - y_offset, 16.0, maxf(16.0, size.y - 58.0)))


func _interact_with_nearby() -> void:
	if _nearby_id.is_empty():
		return
	_walking_to_point = false
	interact_requested.emit(_nearby_id)


func _update_sprite() -> void:
	var height := clampf(_picture.size.y * 0.205, 104.0, 146.0)
	if _npc_chen != null:
		var chen_foot := _screen_point(CHEN_ANCHOR)
		var chen_h := height * 1.06
		var chen_w := chen_h * float(CHEN_NPC.get_width()) / float(CHEN_NPC.get_height())
		_npc_chen.size = Vector2(chen_w, chen_h)
		_npc_chen.position = Vector2(chen_foot.x - chen_w * 0.5, chen_foot.y - chen_h)
		_npc_chen_tag.size = Vector2(58.0, 21.0)
		_npc_chen_tag.position = chen_foot + Vector2(-29.0, -chen_h - 24.0)
	var foot := _screen_point(_place)
	var frame: Rect2 = PLAYER_VIEWS[_facing]
	_sprite.size = Vector2(height * frame.size.x / frame.size.y, height)
	var hop := absf(sin(_gait)) * 4.0 if _is_walking else 0.0
	_sprite.position = Vector2(foot.x - _sprite.size.x * 0.5, foot.y - height - hop)
	_player_tag.size = Vector2(26.0, 21.0)
	_player_tag.position = foot + Vector2(-13.0, -height - 24.0 - hop)


func _face(direction: String) -> void:
	if _facing == direction:
		return
	_facing = direction
	if not _player_frames.has(direction):
		var rect := Rect2i(PLAYER_VIEWS[direction])
		var frame := PLAYER_SHEET.get_image().get_region(rect)
		frame.resize(roundi(240.0 * rect.size.x / rect.size.y), 240, Image.INTERPOLATE_LANCZOS)
		_remove_sprite_page(frame, direction in ["down", "up"])
		_player_frames[direction] = ImageTexture.create_from_image(frame)
	_sprite.texture = _player_frames[direction]


func _draw() -> void:
	if _picture.size == Vector2.ZERO:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color("142e2f"))
	draw_texture_rect(MAP_ART, _picture, false)
	for stop in _entries:
		var ground := _screen_point(stop["anchor"])
		var guided := str(stop["id"]) == _next_id
		var ring := GUIDE if guided else (MINT if bool(stop["unlocked"]) else Color("ced8d0"))
		draw_set_transform(ground, 0.0, Vector2(1.0, 0.42))
		draw_circle(Vector2.ZERO, 22.0 if guided else 15.0, Color(INK, 0.72))
		draw_arc(Vector2.ZERO, 21.0 if guided else 14.0, 0.0, TAU, 24, ring, 2.5, true)
		draw_circle(Vector2.ZERO, 5.0, ring)
	if _walking_to_point:
		draw_set_transform(_screen_point(_destination), 0.0, Vector2(1.0, 0.45))
		draw_arc(Vector2.ZERO, 12.0, 0.0, TAU, 20, Color("ecfff7"), 2.0, true)
	draw_set_transform(_screen_point(CHEN_ANCHOR), 0.0, Vector2(1.0, 0.42))
	draw_circle(Vector2.ZERO, 16.0, Color(INK, 0.62))
	draw_set_transform(_screen_point(_place), 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, 17.0, Color(INK, 0.70))
	draw_arc(Vector2.ZERO, 16.0, 0.0, TAU, 20, MINT, 2.0, true)
	draw_set_transform(Vector2.ZERO)


func _screen_point(normalized: Vector2) -> Vector2:
	return _picture.position + normalized * _picture.size


func _floor_point(point: Vector2) -> Vector2:
	if Geometry2D.is_point_in_polygon(point, _floor):
		return point
	var nearest := _floor[0]
	for i in range(_floor.size()):
		var edge := Geometry2D.get_closest_point_to_segment(point, _floor[i], _floor[(i + 1) % _floor.size()])
		if point.distance_squared_to(edge) < point.distance_squared_to(nearest):
			nearest = edge
	return nearest


func _entry(id: String) -> Dictionary:
	for stop in _entries:
		if str(stop["id"]) == id:
			return stop
	return {}


func _remove_sprite_page(frame: Image, has_leg_gap: bool) -> void:
	# Only remove paper connected to the edge (and between the front/back legs).
	# This leaves light pixels inside the locked character silhouette opaque.
	frame.convert(Image.FORMAT_RGBA8)
	var width := frame.get_width()
	var height := frame.get_height()
	var bytes := frame.get_data()
	var pending := PackedInt32Array()
	for x in range(width):
		pending.append(x)
		pending.append((height - 1) * width + x)
	for y in range(1, height - 1):
		pending.append(y * width)
		pending.append(y * width + width - 1)
	if has_leg_gap:
		pending.append(roundi(height * 0.86) * width + roundi(width * 0.5))
	var cursor := 0
	while cursor < pending.size():
		var pixel := pending[cursor]
		cursor += 1
		var i := pixel * 4
		if bytes[i + 3] == 0:
			continue
		if absi(bytes[i] - 235) > 17 or absi(bytes[i + 1] - 231) > 17 or absi(bytes[i + 2] - 229) > 17:
			continue
		bytes[i + 3] = 0
		if pixel % width > 0:
			pending.append(pixel - 1)
		if pixel % width < width - 1:
			pending.append(pixel + 1)
		if pixel >= width:
			pending.append(pixel - width)
		if pixel < width * (height - 1):
			pending.append(pixel + width)
	frame.set_data(width, height, false, Image.FORMAT_RGBA8, bytes)


func _label(value: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


func _box(fill: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(2)
	style.set_corner_radius_all(12)
	style.content_margin_left = 9
	style.content_margin_right = 9
	style.content_margin_top = 5
	style.content_margin_bottom = 5
	return style
