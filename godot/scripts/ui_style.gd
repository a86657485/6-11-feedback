extends RefCounted

const INK := Color("213b36")
const MUTED := Color("536660")
const PAPER := Color("fff8e8")
const SAND := Color("efe3c8")
const LINE := Color("d6cbb3")
const FOREST := Color("193732")
const TEAL := Color("22685d")
const GOLD := Color("ffcd79")
const WHITE := Color("fff9ea")
const WARN := Color("c94a38")
const WARN_BG := Color("fff1ed")


static func box(color: Color, border: Color, radius: int = 12, padding: Vector2 = Vector2(16, 10)) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left = padding.x
	style.content_margin_right = padding.x
	style.content_margin_top = padding.y
	style.content_margin_bottom = padding.y
	return style


static func classroom(source: Theme) -> Theme:
	var style := source.duplicate() as Theme
	var font := source.default_font.duplicate() as Font
	font.fallbacks = [preload("res://assets/ui/fonts/NotoSansCJKsc-RPG.otf")]
	style.default_font = font
	style.set_color("font_color", "Label", INK)
	style.set_stylebox("panel", "PanelContainer", box(PAPER, LINE, 14))
	for kind in ["Button", "OptionButton", "MenuButton"]:
		style.set_stylebox("normal", kind, box(PAPER, LINE, 9, Vector2(14, 8)))
		style.set_stylebox("hover", kind, box(Color("fae6b5"), Color("a98144"), 9, Vector2(14, 8)))
		style.set_stylebox("pressed", kind, box(Color("d7ecdf"), TEAL, 9, Vector2(14, 8)))
		style.set_stylebox("hover_pressed", kind, box(Color("cce7d8"), TEAL, 9, Vector2(14, 8)))
		style.set_stylebox("disabled", kind, box(Color("e7e3d7"), LINE, 9, Vector2(14, 8)))
		var focus := box(Color.TRANSPARENT, TEAL, 9, Vector2.ZERO)
		focus.set_border_width_all(2)
		style.set_stylebox("focus", kind, focus)
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			style.set_color(state, kind, INK)
		style.set_color("font_disabled_color", kind, MUTED)
	# PopupMenu (OptionButton dropdown) — high contrast dark ink on warm sand highlight
	style.set_color("font_color", "PopupMenu", INK)
	style.set_color("font_hover_color", "PopupMenu", INK)
	style.set_color("font_accelerator_color", "PopupMenu", MUTED)
	style.set_stylebox("panel", "PopupMenu", box(PAPER, Color("a98144"), 8, Vector2(6, 6)))
	style.set_stylebox("hover", "PopupMenu", box(Color("f7dfa1"), Color("c49645"), 6, Vector2(6, 4)))
	# ItemList (Login student list) — fix white-on-beige unreadable selected state!
	style.set_color("font_color", "ItemList", INK)
	style.set_color("font_selected_color", "ItemList", WHITE)
	style.set_color("font_hovered_color", "ItemList", INK)
	style.set_color("font_hovered_selected_color", "ItemList", WHITE)
	style.set_stylebox("panel", "ItemList", box(WHITE, LINE, 8, Vector2(10, 6)))
	style.set_stylebox("hovered", "ItemList", box(Color("f8e9c1"), Color("d4b678"), 6, Vector2(8, 5)))
	style.set_stylebox("selected", "ItemList", box(TEAL, FOREST, 6, Vector2(8, 5)))
	style.set_stylebox("selected_focus", "ItemList", box(TEAL, FOREST, 6, Vector2(8, 5)))
	style.set_stylebox("hovered_selected", "ItemList", box(Color("1c584f"), FOREST, 6, Vector2(8, 5)))
	style.set_stylebox("hovered_selected_focus", "ItemList", box(Color("1c584f"), FOREST, 6, Vector2(8, 5)))
	# LineEdit
	style.set_color("font_color", "LineEdit", INK)
	style.set_color("font_selected_color", "LineEdit", WHITE)
	style.set_color("selection_color", "LineEdit", TEAL)
	style.set_color("font_placeholder_color", "LineEdit", MUTED)
	style.set_color("caret_color", "LineEdit", INK)
	style.set_stylebox("normal", "LineEdit", box(WHITE, Color("9ab5aa"), 8, Vector2(12, 8)))
	var le_focus := box(WHITE, TEAL, 8, Vector2(12, 8))
	le_focus.set_border_width_all(2)
	style.set_stylebox("focus", "LineEdit", le_focus)
	# CheckBox — clear card look instead of solid grey block
	style.set_stylebox("normal", "CheckBox", box(WHITE, LINE, 9, Vector2(12, 8)))
	style.set_stylebox("hover", "CheckBox", box(Color("faf0d4"), Color("b8914a"), 9, Vector2(12, 8)))
	style.set_stylebox("pressed", "CheckBox", box(Color("ddf2e7"), TEAL, 9, Vector2(12, 8)))
	style.set_stylebox("hover_pressed", "CheckBox", box(Color("d0ecdd"), TEAL, 9, Vector2(12, 8)))
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		style.set_color(state, "CheckBox", INK)
	style.set_color("font_disabled_color", "CheckBox", MUTED)
	return style


static func emphasize(button: Button) -> void:
	button.add_theme_stylebox_override("normal", box(TEAL, TEAL, 9, Vector2(16, 8)))
	button.add_theme_stylebox_override("hover", box(Color("32796d"), TEAL, 9, Vector2(16, 8)))
	button.add_theme_stylebox_override("pressed", box(FOREST, FOREST, 9, Vector2(16, 8)))
	button.add_theme_stylebox_override("hover_pressed", box(FOREST, FOREST, 9, Vector2(16, 8)))
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(state, WHITE)


static func warn_button(button: Button) -> void:
	button.add_theme_stylebox_override("normal", box(WARN, Color("993224"), 9, Vector2(16, 8)))
	button.add_theme_stylebox_override("hover", box(Color("db5a46"), Color("993224"), 9, Vector2(16, 8)))
	button.add_theme_stylebox_override("pressed", box(Color("a33526"), Color("782115"), 9, Vector2(16, 8)))
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(state, WHITE)
