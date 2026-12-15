extends CanvasLayer
## Интерфейс в полёте: прочность, батарея, газ, боезапас и перезарядка,
## прицел, метки врагов, мини-карта, пауза и итоги боя.

var flight
var hp_bar: ProgressBar
var bat_bar: ProgressBar
var thr_bar: ProgressBar
var hp_text: Label
var bat_text: Label
var flight_text: Label
var weapon_labels = {}
var weapon_bars = {}
var wave_label: Label
var coins_label: Label
var msg_label: Label
var msg_t = 0.0
var vignette: ColorRect
var flash = 0.0
var minimap
var overlay
var pause_panel: PanelContainer
var result_panel: PanelContainer
var result_title: Label
var result_text: Label
var big_map = false


func setup(f) -> void:
	flight = f
	process_mode = Node.PROCESS_MODE_ALWAYS
	var root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UI.make_theme()
	add_child(root)

	overlay = Overlay.new()
	overlay.flight = flight
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(overlay)

	vignette = ColorRect.new()
	vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vignette.color = Color(0.8, 0.05, 0.05, 0.0)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(vignette)

	# Слева сверху: состояние самолёта
	var status = PanelContainer.new()
	status.position = Vector2(16, 16)
	status.custom_minimum_size = Vector2(300, 0)
	root.add_child(status)
	var sv = VBoxContainer.new()
	status.add_child(sv)
	hp_text = UI.label("", 15)
	sv.add_child(hp_text)
	hp_bar = UI.bar(Color("e05a4f"), 1.0, 14)
	sv.add_child(hp_bar)
	bat_text = UI.label("", 15)
	sv.add_child(bat_text)
	bat_bar = UI.bar(Color("f2c14e"), 1.0, 14)
	sv.add_child(bat_bar)
	sv.add_child(UI.label("Газ", 15))
	thr_bar = UI.bar(Color("5fa8d3"), 1.0, 10)
	sv.add_child(thr_bar)
	flight_text = UI.label("", 15, UI.MUTED)
	sv.add_child(flight_text)

	# Справа снизу: оружие
	var wp = PanelContainer.new()
	wp.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	wp.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	wp.grow_vertical = Control.GROW_DIRECTION_BEGIN
	wp.offset_right = -16
	wp.offset_bottom = -16
	wp.custom_minimum_size = Vector2(300, 0)
	root.add_child(wp)
	var wv = VBoxContainer.new()
	wp.add_child(wv)
	for slot in ["gun", "rocket", "turret"]:
		if not flight.player.has_kind(slot):
			continue
		var l = UI.label("", 17)
		wv.add_child(l)
		weapon_labels[slot] = l
		var b = UI.bar(Color("81b29a"), 1.0, 8)
		wv.add_child(b)
		weapon_bars[slot] = b

	# Сверху по центру: волна и монеты
	var top = VBoxContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	top.grow_horizontal = Control.GROW_DIRECTION_BOTH
	top.offset_top = 14
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top)
	wave_label = UI.label("", 20, UI.ACCENT)
	wave_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(wave_label)
	coins_label = UI.label("", 18)
	coins_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(coins_label)

	msg_label = UI.label("", 28, Color.WHITE)
	msg_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	msg_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	msg_label.offset_top = -170
	msg_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg_label.add_theme_color_override("font_outline_color", Color.BLACK)
	msg_label.add_theme_constant_override("outline_size", 6)
	root.add_child(msg_label)

	var help = UI.label("Мышь — прицел · ЛКМ пушки · ПКМ ракеты · W/S газ · A/D поворот · R перезарядка · M карта · Esc пауза", 12, Color(1, 1, 1, 0.6))
	help.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	help.grow_horizontal = Control.GROW_DIRECTION_BOTH
	help.offset_top = -30
	root.add_child(help)

	minimap = MiniMap.new()
	minimap.flight = flight
	minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(minimap)
	_layout_map()

	pause_panel = _menu_panel(root, "Пауза")
	var pv = pause_panel.get_child(0)
	pv.add_child(UI.label("Вернуться на базу — заработанные монеты сохранятся.", 15, UI.MUTED))
	pv.add_child(UI.button("Продолжить", toggle_pause, 22))
	pv.add_child(UI.button("Вернуться в ангар", _quit_to_hangar, 22))
	pause_panel.visible = false

	result_panel = _menu_panel(root, "")
	var rv = result_panel.get_child(0)
	result_title = rv.get_child(0) as Label
	result_text = UI.label("", 18)
	rv.add_child(result_text)
	rv.add_child(UI.big_button("В АНГАР", _back_after_result))
	result_panel.visible = false


func _menu_panel(root: Control, title: String) -> PanelContainer:
	var p = PanelContainer.new()
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	p.custom_minimum_size = Vector2(460, 0)
	root.add_child(p)
	var v = VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	var t = UI.label(title, 34, UI.ACCENT)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	return p


func _layout_map() -> void:
	minimap.big = big_map
	if big_map:
		minimap.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		minimap.offset_left = -330
		minimap.offset_right = 330
		minimap.offset_top = -330
		minimap.offset_bottom = 330
	else:
		minimap.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
		minimap.offset_left = 16
		minimap.offset_right = 256
		minimap.offset_top = -256
		minimap.offset_bottom = -16


func _process(delta: float) -> void:
	if flight == null:
		return
	var p = flight.player
	hp_bar.value = p.hp / p.max_hp
	hp_text.text = "Прочность  %d / %d" % [ceil(p.hp), p.max_hp]
	bat_bar.value = p.battery / p.max_battery
	bat_text.text = "Аккумулятор  %d%%" % int(100.0 * p.battery / p.max_battery)
	thr_bar.value = p.throttle
	var extra = ""
	if p.in_repair:
		extra = "\nРЕМОНТ И ЗАРЯДКА..."
	if p.out_of_bounds:
		extra = "\nВНЕ ЗОНЫ! Вернись назад"
	elif p.low_alt_warning:
		extra = "\nНИЗКО! Набери высоту"
	flight_text.text = "Скорость %d км/ч   Высота %d м%s" % [p.speed * 3.6, p.global_position.y, extra]

	# Оружие одного вида складываем: «Пушки x3: 120 / 180, запас 900»
	for slot in weapon_labels:
		var l: Label = weapon_labels[slot]
		var b: ProgressBar = weapon_bars[slot]
		var mag = 0
		var mag_max = 0
		var reserve = 0
		var n = 0
		var reloading = false
		var reload_k = 1.0
		for w in p.weapons:
			if w["kind"] != slot:
				continue
			n += 1
			mag += int(w["mag"])
			mag_max += int(w["cfg"]["mag"])
			reserve += int(w["reserve"])
			if w["reloading"]:
				reloading = true
				reload_k = min(reload_k, 1.0 - w["reload_t"] / w["cfg"]["reload"])
		var base = {"gun": "Пушки", "rocket": "Ракеты", "turret": "Турели (авто)"}[slot]
		if n > 1:
			base += " x%d" % n
		if reloading and mag == 0:
			l.text = "%s: ПЕРЕЗАРЯДКА  (запас %d)" % [base, reserve]
			l.add_theme_color_override("font_color", UI.ACCENT)
			b.value = reload_k
		else:
			l.text = "%s: %d / %d   запас %d" % [base, mag, mag_max, reserve]
			var empty = mag <= 0 and reserve <= 0
			l.add_theme_color_override("font_color", Color("e05a4f") if empty else UI.TEXT)
			b.value = float(mag) / float(max(1, mag_max))

	wave_label.text = flight.status_text()
	coins_label.text = "Монеты за вылет: %d   Сбито: %d" % [flight.earned, flight.kills]

	if msg_t > 0.0:
		msg_t -= delta
		msg_label.modulate.a = clamp(msg_t * 2.0, 0.0, 1.0)
	else:
		msg_label.text = ""
	flash = max(0.0, flash - delta * 2.5)
	vignette.color.a = flash * 0.35


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and not result_panel.visible:
		toggle_pause()
	elif event.is_action_pressed("map"):
		big_map = not big_map
		_layout_map()


func message(text: String, duration: float = 2.0) -> void:
	if msg_label.text == text and msg_t > 0.3:
		return
	msg_label.text = text
	msg_t = duration


func hit_flash() -> void:
	flash = min(1.0, flash + 0.35)


func toggle_pause() -> void:
	var paused = not get_tree().paused
	get_tree().paused = paused
	pause_panel.visible = paused
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if paused else Input.MOUSE_MODE_CAPTURED


func show_result(title: String, text: String) -> void:
	result_title.text = title
	result_text.text = text
	result_panel.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _quit_to_hangar() -> void:
	get_tree().paused = false
	flight.quit_to_hangar()


func _back_after_result() -> void:
	get_tree().paused = false
	flight.finished.emit()


# --- Прицел и метки врагов ----------------------------------------------------

class Overlay extends Control:
	var flight

	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var cam: Camera3D = flight.cam
		var p = flight.player
		var font = ThemeDB.fallback_font
		var rect = Rect2(Vector2.ZERO, size)
		if p.alive:
			# Прицел — куда смотрит мышь
			var s = cam.unproject_position(flight.aim_point)
			var c = Color(1, 1, 1, 0.9)
			draw_arc(s, 16, 0, TAU, 28, c, 2.0)
			draw_line(s + Vector2(-30, 0), s + Vector2(-12, 0), c, 2.0)
			draw_line(s + Vector2(12, 0), s + Vector2(30, 0), c, 2.0)
			draw_line(s + Vector2(0, 12), s + Vector2(0, 26), c, 2.0)
			draw_circle(s, 2, c)
			# Куда сейчас смотрит нос самолёта
			var nose = p.global_position + p.forward() * 800.0
			if not cam.is_position_behind(nose):
				draw_arc(cam.unproject_position(nose), 7, 0, TAU, 16, Color(0.6, 1.0, 0.7, 0.8), 2.0)
		var gun_speed = 420.0
		for w in p.weapons:
			if w["kind"] == "gun":
				gun_speed = w["cfg"]["speed"]
				break
		for e in flight.enemies:
			if not is_instance_valid(e) or not e.alive:
				continue
			var pos = e.global_position
			var dist = pos.distance_to(cam.global_position)
			var red = Color(1.0, 0.3, 0.25, 0.95)
			var s2 = cam.unproject_position(pos)
			if cam.is_position_behind(pos) or not rect.grow(-20).has_point(s2):
				var local = cam.global_transform.affine_inverse() * pos
				var v = Vector2(local.x, -local.y)
				if v.length() < 0.01:
					v = Vector2(0, 1)
				v = v.normalized()
				var c2 = size * 0.5
				var edge = c2 + v * (min(size.x, size.y) * 0.44)
				var perp = Vector2(-v.y, v.x)
				draw_colored_polygon(PackedVector2Array([edge + v * 16, edge + perp * 9, edge - perp * 9]), red)
				continue
			var r = clamp(3000.0 / max(dist, 1.0), 12.0, 46.0)
			if e == flight.locked:
				var yc = Color(1.0, 0.85, 0.2)
				var rr = r + 6.0 + 4.0 * sin(Time.get_ticks_msec() * 0.012)
				draw_rect(Rect2(s2 - Vector2(rr, rr), Vector2(rr, rr) * 2), yc, false, 3.0)
				draw_string(font, s2 + Vector2(-rr, -rr - 14), "ЗАХВАТ", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, yc)
			draw_rect(Rect2(s2 - Vector2(r, r), Vector2(r, r) * 2), red, false, 2.0)
			var hpw = r * 2.0
			draw_rect(Rect2(s2 + Vector2(-r, -r - 9), Vector2(hpw, 4)), Color(0, 0, 0, 0.6))
			draw_rect(Rect2(s2 + Vector2(-r, -r - 9), Vector2(hpw * e.hp / e.max_hp, 4)), red)
			draw_string(font, s2 + Vector2(-r, r + 16), "%s  %d м" % [e.cfg["name"], dist], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, red)
			# Точка упреждения: куда целиться, чтобы попасть
			if dist < 700.0:
				var lead = pos + (e.velocity - p.velocity) * (dist / gun_speed)
				if not cam.is_position_behind(lead):
					var ls = cam.unproject_position(lead)
					draw_arc(ls, 6, 0, TAU, 16, Color(1, 0.85, 0.3, 0.9), 2.0)
		# Союзники — синие метки
		for a in flight.allies:
			if not is_instance_valid(a) or not a.alive:
				continue
			if cam.is_position_behind(a.global_position):
				continue
			var as2 = cam.unproject_position(a.global_position)
			if rect.has_point(as2):
				var blue = Color(0.4, 0.7, 1.0, 0.9)
				draw_circle(as2, 4, blue)
				draw_string(font, as2 + Vector2(-26, -10), "Союзник", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, blue)
		# Метка базы (кольцо ремонта)
		var base = flight.repair_center
		if not cam.is_position_behind(base):
			var bs = cam.unproject_position(base)
			if rect.has_point(bs):
				draw_string(font, bs + Vector2(-40, 0), "БАЗА: ремонт", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.4, 1.0, 0.5))


# --- Мини-карта -----------------------------------------------------------------

class MiniMap extends Control:
	var flight
	var big = false

	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var c = size * 0.5
		var R = min(size.x, size.y) * 0.5
		var p = flight.player
		var world_r = flight.MAP_RADIUS * 1.05 if big else 1800.0
		var k = R / world_r
		var f = p.forward()
		var heading = Vector2(f.x, f.z)
		var rot = 0.0
		var center = Vector2(p.global_position.x, p.global_position.z)
		if big:
			center = Vector2.ZERO
		elif heading.length() > 0.01:
			rot = -PI / 2.0 - heading.angle()
		draw_circle(c, R, Color(0.05, 0.22, 0.36, 0.88))
		# Граница зоны
		var bc = _to_map(Vector2.ZERO, center, rot, k, c)
		if big:
			draw_arc(bc, flight.MAP_RADIUS * k, 0, TAU, 64, Color(1, 0.3, 0.3, 0.5), 2.0)
		for isl in flight.islands:
			var ip = _to_map(Vector2(isl["c"].x, isl["c"].z), center, rot, k, c)
			if ip.distance_to(c) < R:
				draw_circle(ip, max(2.0, isl["r"] * k), Color("d8c38f"))
		var base = _to_map(Vector2(flight.base_pos.x, flight.base_pos.z), center, rot, k, c)
		if base.distance_to(c) < R:
			draw_arc(base, max(5.0, flight.REPAIR_RADIUS * k), 0, TAU, 24, Color(0.3, 1, 0.4), 2.0)
			draw_rect(Rect2(base - Vector2(3, 6), Vector2(6, 12)), Color(0.75, 0.78, 0.8))
		for e in flight.enemies:
			if not is_instance_valid(e) or not e.alive:
				continue
			var ep = _to_map(Vector2(e.global_position.x, e.global_position.z), center, rot, k, c)
			if ep.distance_to(c) > R - 4:
				ep = c + (ep - c).normalized() * (R - 4)
			draw_circle(ep, 4, Color(1, 0.3, 0.25))
		for a in flight.allies:
			if not is_instance_valid(a) or not a.alive:
				continue
			var apos = _to_map(Vector2(a.global_position.x, a.global_position.z), center, rot, k, c)
			if apos.distance_to(c) < R - 4:
				draw_circle(apos, 3.5, Color(0.4, 0.7, 1.0))
		# Игрок
		var pp = _to_map(Vector2(p.global_position.x, p.global_position.z), center, rot, k, c)
		var dir = Vector2(0, -1)
		if big and heading.length() > 0.01:
			dir = heading.normalized()
		var perp = Vector2(-dir.y, dir.x)
		draw_colored_polygon(PackedVector2Array([pp + dir * 10, pp - dir * 6 + perp * 6, pp - dir * 6 - perp * 6]), Color.WHITE)
		draw_arc(c, R, 0, TAU, 64, Color(1, 1, 1, 0.5), 2.0)
		if big:
			draw_string(ThemeDB.fallback_font, Vector2(c.x - 60, 26), "КАРТА ЗОНЫ (M)", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)

	func _to_map(w: Vector2, center: Vector2, rot: float, k: float, c: Vector2) -> Vector2:
		return c + (w - center).rotated(rot) * k
