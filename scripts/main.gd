extends Node
## Переключает экраны: Ангар <-> Полёт.

const HangarScript = preload("res://scripts/hangar.gd")
const FlightScript = preload("res://scripts/flight.gd")

var current: Node = null


func _ready() -> void:
	var args = OS.get_cmdline_user_args()
	if args.has("--selftest"):
		var t = load("res://tools/selftest.gd").new()
		add_child(t)
		t.run(self)
		return
	if args.has("--flight"):
		start_flight()
	else:
		show_hangar()
	# Для отладки: --shot=путь.png --after=секунды — сохранить скриншот и выйти
	for a in args:
		if a.begins_with("--shot="):
			_screenshot_later(a.substr(7), _arg_float(args, "--after=", 3.0))


func _arg_float(args: PackedStringArray, prefix: String, def: float) -> float:
	for a in args:
		if a.begins_with(prefix):
			return a.substr(prefix.length()).to_float()
	return def


func _screenshot_later(path: String, after: float) -> void:
	await get_tree().create_timer(after, true).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	get_tree().quit()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("fullscreen"):
		var fs = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if fs else DisplayServer.WINDOW_MODE_FULLSCREEN)


func _clear() -> void:
	get_tree().paused = false
	if current:
		remove_child(current)
		current.queue_free()
		current = null


func show_hangar() -> void:
	_clear()
	var h = HangarScript.new()
	h.launch_requested.connect(start_flight)
	add_child(h)
	current = h


func start_flight() -> void:
	_clear()
	var f = FlightScript.new()
	f.finished.connect(show_hangar)
	add_child(f)
	current = f
