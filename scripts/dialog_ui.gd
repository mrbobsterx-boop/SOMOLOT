extends PanelContainer
## Окно разговора с NPC: имя, текст печатается по буквам с «голосом»,
## ниже — варианты ответа.

signal closed

var name_label: Label
var text_label: Label
var choices_box: HBoxContainer
var full_text = ""
var shown = 0.0
var pitch = 1.0
var voice_t = 0.0
var pending_choices = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	offset_bottom = -30
	custom_minimum_size = Vector2(900, 0)
	var v = VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	add_child(v)
	name_label = UI.label("", 24, UI.ACCENT)
	v.add_child(name_label)
	text_label = UI.label("", 20)
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_label.custom_minimum_size = Vector2(860, 70)
	v.add_child(text_label)
	choices_box = HBoxContainer.new()
	choices_box.add_theme_constant_override("separation", 8)
	v.add_child(choices_box)
	visible = false


func open(speaker: String, color: Color, voice_pitch: float) -> void:
	name_label.text = speaker
	name_label.add_theme_color_override("font_color", color.lightened(0.2))
	pitch = voice_pitch
	visible = true


## Сказать фразу и показать варианты ответа: [[текст, Callable], ...]
func say(text: String, choices: Array) -> void:
	full_text = text
	shown = 0.0
	text_label.text = ""
	pending_choices = choices
	UI.clear(choices_box)


func _show_choices() -> void:
	UI.clear(choices_box)
	for c in pending_choices:
		var b = UI.button(c[0], _pick.bind(c[1]), 16)
		b.custom_minimum_size = Vector2(0, 44)
		choices_box.add_child(b)
	pending_choices = []
	if choices_box.get_child_count() > 0:
		choices_box.get_child(0).grab_focus()


func _pick(cb: Callable) -> void:
	Sfx.play("click")
	cb.call()


func close() -> void:
	visible = false
	closed.emit()


func _process(delta: float) -> void:
	if not visible:
		return
	if shown < full_text.length():
		shown = min(full_text.length(), shown + delta * 45.0)
		text_label.text = full_text.substr(0, int(shown))
		voice_t -= delta
		if voice_t <= 0.0:
			voice_t = 0.09
			Sfx.voice(pitch)
		if shown >= full_text.length():
			_show_choices()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	# Клик / E — дописать текст сразу
	if (event.is_action_pressed("interact") or (event is InputEventMouseButton and event.pressed)) and shown < full_text.length():
		shown = full_text.length()
		text_label.text = full_text
		_show_choices()
		get_viewport().set_input_as_handled()
