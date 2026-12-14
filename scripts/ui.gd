class_name UI
extends RefCounted
## Общий стиль интерфейса и маленькие помощники для создания кнопок и надписей.

const ACCENT = Color("f2c14e")
const BG = Color(0.07, 0.09, 0.13, 0.9)
const TEXT = Color(0.92, 0.94, 0.97)
const MUTED = Color(0.62, 0.68, 0.76)


static func flat(color: Color, radius: int = 10, margin: int = 12, border: Color = Color(0, 0, 0, 0)) -> StyleBoxFlat:
	var s = StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(margin)
	if border.a > 0.0:
		s.border_color = border
		s.set_border_width_all(2)
	return s


static func make_theme() -> Theme:
	var t = Theme.new()
	t.default_font_size = 17
	t.set_stylebox("panel", "PanelContainer", flat(BG, 14, 14))
	t.set_stylebox("panel", "Panel", flat(BG, 14, 14))
	t.set_stylebox("normal", "Button", flat(Color(0.16, 0.2, 0.27), 8, 10))
	t.set_stylebox("hover", "Button", flat(Color(0.22, 0.28, 0.38), 8, 10))
	t.set_stylebox("pressed", "Button", flat(Color(0.12, 0.15, 0.2), 8, 10))
	t.set_stylebox("disabled", "Button", flat(Color(0.12, 0.13, 0.16), 8, 10))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", Color(0.45, 0.48, 0.52))
	t.set_color("font_color", "Label", TEXT)
	t.set_stylebox("panel", "TabContainer", flat(Color(0, 0, 0, 0), 0, 6))
	t.set_stylebox("tab_selected", "TabContainer", flat(Color(0.2, 0.26, 0.36), 8, 10))
	t.set_stylebox("tab_unselected", "TabContainer", flat(Color(0.1, 0.12, 0.17), 8, 10))
	t.set_stylebox("tab_hovered", "TabContainer", flat(Color(0.16, 0.2, 0.28), 8, 10))
	t.set_color("font_selected_color", "TabContainer", ACCENT)
	t.set_color("font_unselected_color", "TabContainer", MUTED)
	t.set_stylebox("background", "ProgressBar", flat(Color(0.12, 0.14, 0.18), 5, 0))
	t.set_stylebox("fill", "ProgressBar", flat(ACCENT, 5, 0))
	return t


static func label(text: String, size: int = 17, color: Color = TEXT) -> Label:
	var l = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


static func button(text: String, callback: Callable, size: int = 17) -> Button:
	var b = Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", size)
	b.pressed.connect(callback)
	return b


static func big_button(text: String, callback: Callable) -> Button:
	var b = button(text, callback, 26)
	b.custom_minimum_size = Vector2(0, 64)
	b.add_theme_stylebox_override("normal", flat(Color("d9822b"), 10, 12))
	b.add_theme_stylebox_override("hover", flat(Color("f0993a"), 10, 12))
	b.add_theme_stylebox_override("pressed", flat(Color("b86a1f"), 10, 12))
	return b


static func bar(color: Color, max_value: float = 100.0, height: int = 14) -> ProgressBar:
	var p = ProgressBar.new()
	p.max_value = max_value
	p.show_percentage = false
	p.custom_minimum_size = Vector2(0, height)
	p.add_theme_stylebox_override("fill", flat(color, 5, 0))
	return p


static func clear(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()
