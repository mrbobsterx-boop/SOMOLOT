extends Node3D
## Ангар: 3D-зал с самолётом на поворотной платформе и меню
## Мастерская / Магазин / Пилоты / Карта.

signal launch_requested

var platform: Node3D
var plane_node: Node3D
var pilot_node: Node3D
var cam: Camera3D
var cam_yaw = 0.7
var cam_pitch = 0.28
var cam_dist = 20.0
var dragging = false

var coins_label: Label
var info_label: Label
var workshop_box: VBoxContainer
var shop_box: VBoxContainer
var pilots_box: VBoxContainer
var map_area: Panel
var zone_info: Label
var stats_box: VBoxContainer


func _ready() -> void:
	_build_world()
	_build_ui()
	refresh()


# --- 3D зал -------------------------------------------------------------------

func _build_world() -> void:
	var env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.05, 0.06, 0.08)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.6, 0.7)
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	var we = WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var concrete = PlaneBuilder.mat(Color(0.36, 0.37, 0.39), 0.0, 0.85)
	var wall = PlaneBuilder.mat(Color(0.25, 0.28, 0.32), 0.3, 0.7)
	var yellow = PlaneBuilder.mat(Color("f2c14e"), 0.0, 0.6)
	var steel = PlaneBuilder.mat(Color(0.5, 0.52, 0.56), 0.8, 0.35)

	# Пол, стены, потолок
	PlaneBuilder.add_mesh(self, PlaneBuilder.box(Vector3(70, 0.2, 60)), concrete, Vector3(0, -0.1, 0))
	PlaneBuilder.add_mesh(self, PlaneBuilder.box(Vector3(70, 22, 0.5)), wall, Vector3(0, 11, 25))
	PlaneBuilder.add_mesh(self, PlaneBuilder.box(Vector3(0.5, 22, 60)), wall, Vector3(-35, 11, 0))
	PlaneBuilder.add_mesh(self, PlaneBuilder.box(Vector3(0.5, 22, 60)), wall, Vector3(35, 11, 0))
	PlaneBuilder.add_mesh(self, PlaneBuilder.box(Vector3(70, 0.5, 60)), wall, Vector3(0, 22, 0))
	# Фермы потолка
	for i in range(-3, 4):
		PlaneBuilder.add_mesh(self, PlaneBuilder.box(Vector3(70, 0.6, 0.6)), steel, Vector3(0, 20.5, i * 8))
	# Открытые ворота с видом на океан (задник)
	var sky_mat = StandardMaterial3D.new()
	sky_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sky_mat.albedo_color = Color(0.45, 0.72, 0.95)
	PlaneBuilder.add_mesh(self, PlaneBuilder.box(Vector3(44, 9, 0.2)), sky_mat, Vector3(0, 13.5, -30))
	var sea_mat = StandardMaterial3D.new()
	sea_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sea_mat.albedo_color = Color(0.1, 0.38, 0.6)
	PlaneBuilder.add_mesh(self, PlaneBuilder.box(Vector3(44, 9, 0.2)), sea_mat, Vector3(0, 4.5, -30))
	PlaneBuilder.add_mesh(self, PlaneBuilder.box(Vector3(13, 22, 0.5)), wall, Vector3(-28.5, 11, -30))
	PlaneBuilder.add_mesh(self, PlaneBuilder.box(Vector3(13, 22, 0.5)), wall, Vector3(28.5, 11, -30))
	PlaneBuilder.add_mesh(self, PlaneBuilder.box(Vector3(44, 4, 0.5)), wall, Vector3(0, 20, -30))
	# Разметка на полу
	for x in [-9.0, 9.0]:
		PlaneBuilder.add_mesh(self, PlaneBuilder.box(Vector3(0.4, 0.02, 50)), yellow, Vector3(x, 0.01, -4))
	# Верстаки и ящики
	var wood = PlaneBuilder.mat(Color(0.55, 0.38, 0.22), 0.0, 0.8)
	var red = PlaneBuilder.mat(Color(0.75, 0.2, 0.15), 0.2, 0.6)
	PlaneBuilder.add_mesh(self, PlaneBuilder.box(Vector3(8, 1.2, 2.5)), steel, Vector3(-24, 0.6, 18))
	PlaneBuilder.add_mesh(self, PlaneBuilder.box(Vector3(1.4, 1.0, 0.8)), red, Vector3(-26, 1.7, 18))
	PlaneBuilder.add_mesh(self, PlaneBuilder.box(Vector3(2, 2, 2)), wood, Vector3(24, 1, 16))
	PlaneBuilder.add_mesh(self, PlaneBuilder.box(Vector3(2, 2, 2)), wood, Vector3(26.5, 1, 17))
	PlaneBuilder.add_mesh(self, PlaneBuilder.box(Vector3(2, 2, 2)), wood, Vector3(25, 3, 16.5))
	for i in 3:
		PlaneBuilder.add_mesh(self, PlaneBuilder.cylinder(0.7, 0.7, 1.8, 12), red, Vector3(-28 + i * 1.6, 0.9, -18))

	# Свет
	var sun = DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.5, 0)
	sun.light_energy = 0.5
	sun.shadow_enabled = true
	add_child(sun)
	for x in [-12.0, 0.0, 12.0]:
		var l = OmniLight3D.new()
		l.position = Vector3(x, 16, 2)
		l.omni_range = 30
		l.light_energy = 1.6
		l.light_color = Color(1.0, 0.93, 0.82)
		l.shadow_enabled = x == 0.0
		add_child(l)
		PlaneBuilder.add_mesh(self, PlaneBuilder.box(Vector3(3, 0.3, 1)), _emissive(Color(1, 0.95, 0.85)), Vector3(x, 19.8, 2))

	# Поворотная платформа
	PlaneBuilder.add_mesh(self, PlaneBuilder.cylinder(9, 9.5, 0.6, 48), steel, Vector3(0, 0.3, 0))
	PlaneBuilder.add_mesh(self, PlaneBuilder.cylinder(9.6, 9.6, 0.1, 48), _emissive(Color("f2c14e")), Vector3(0, 0.05, 0))
	platform = Node3D.new()
	platform.position = Vector3(0, 0.6, 0)
	add_child(platform)

	cam = Camera3D.new()
	cam.fov = 50
	add_child(cam)
	cam.current = true
	_update_camera()


func _emissive(c: Color) -> StandardMaterial3D:
	var m = StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = 2.0
	return m


func _update_camera() -> void:
	var target = Vector3(0, 2.5, 0)
	var off = Vector3(sin(cam_yaw) * cos(cam_pitch), sin(cam_pitch), cos(cam_yaw) * cos(cam_pitch)) * cam_dist
	cam.position = target + off
	cam.look_at(target, Vector3.UP)
	# Сдвигаем картинку, чтобы самолёт был между панелями
	cam.h_offset = -2.2


func _process(delta: float) -> void:
	if not dragging:
		cam_yaw += delta * 0.12
	if platform:
		for c in platform.get_children():
			if c.has_meta("info"):
				PlaneBuilder.spin_props(c, 6.0, delta)
	_update_camera()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			dragging = event.pressed
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			cam_dist = max(10.0, cam_dist - 1.5)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			cam_dist = min(36.0, cam_dist + 1.5)
	elif event is InputEventMouseMotion and dragging:
		cam_yaw -= event.relative.x * 0.008
		cam_pitch = clamp(cam_pitch + event.relative.y * 0.005, 0.05, 1.2)


func _rebuild_plane() -> void:
	if plane_node:
		plane_node.queue_free()
	if pilot_node:
		pilot_node.queue_free()
	var p = Save.pilot()
	plane_node = PlaneBuilder.build(Save.data["build"], null, p["color"])
	var info = plane_node.get_meta("info")
	plane_node.position = Vector3(0, 1.6 + info["rad"], 0)
	platform.add_child(plane_node)
	pilot_node = PlaneBuilder.build_pilot(p["color"])
	pilot_node.position = Vector3(info["span"] * 0.5 + 2.0, 0, 3.0)
	pilot_node.rotation.y = 0.6
	platform.add_child(pilot_node)


# --- Интерфейс ------------------------------------------------------------------

func _build_ui() -> void:
	var layer = CanvasLayer.new()
	add_child(layer)
	var root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UI.make_theme()
	layer.add_child(root)

	# Верхняя полоса
	var top = HBoxContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 20
	top.offset_right = -20
	top.offset_top = 12
	top.offset_bottom = 60
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top)
	top.add_child(UI.label("SOMOLOT  ·  АНГАР", 30, UI.ACCENT))
	var spacer = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(spacer)
	coins_label = UI.label("", 28, UI.ACCENT)
	top.add_child(coins_label)

	# Левая панель с вкладками
	var left = PanelContainer.new()
	left.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	left.offset_left = 16
	left.offset_right = 500
	left.offset_top = 70
	left.offset_bottom = -16
	root.add_child(left)
	var lv = VBoxContainer.new()
	left.add_child(lv)
	var tabs = TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lv.add_child(tabs)
	workshop_box = _tab(tabs, "Мастерская")
	shop_box = _tab(tabs, "Магазин")
	pilots_box = _tab(tabs, "Пилоты")
	var map_box = _tab(tabs, "Карта")
	info_label = UI.label("Наведи на деталь, чтобы увидеть описание.", 15, UI.MUTED)
	info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_label.custom_minimum_size = Vector2(0, 48)
	lv.add_child(info_label)
	_build_map(map_box)

	# Правая панель: характеристики и вылет
	var right = PanelContainer.new()
	right.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	right.offset_left = -340
	right.offset_right = -16
	right.offset_top = 70
	right.offset_bottom = -16
	root.add_child(right)
	var rv = VBoxContainer.new()
	rv.add_theme_constant_override("separation", 8)
	right.add_child(rv)
	rv.add_child(UI.label("Характеристики", 22, UI.ACCENT))
	stats_box = VBoxContainer.new()
	stats_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rv.add_child(stats_box)
	rv.add_child(UI.label("Чувствительность мыши", 15))
	var sens = HSlider.new()
	sens.min_value = 0.3
	sens.max_value = 2.5
	sens.step = 0.1
	sens.value = float(Save.data.get("mouse_sens", 1.0))
	sens.value_changed.connect(_on_sens)
	rv.add_child(sens)
	rv.add_child(UI.label("Мышь — прицел, самолёт летит за ним.\nЛКМ — пушка, ПКМ — ракеты (самонаведение).\nW/S — газ, A/D — поворот, R — перезарядка.\nКолесо — камера, M — карта, Esc — пауза.", 13, UI.MUTED))
	rv.add_child(UI.big_button("ВЫЛЕТ!", _on_launch))
	var reset = UI.button("Сбросить прогресс", _on_reset, 13)
	rv.add_child(reset)


func _tab(tabs: TabContainer, title: String) -> VBoxContainer:
	var scroll = ScrollContainer.new()
	scroll.name = title
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabs.add_child(scroll)
	var box = VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 8)
	scroll.add_child(box)
	return box


func refresh() -> void:
	coins_label.text = "Монеты: %d" % Save.coins()
	_rebuild_plane()
	_fill_workshop()
	_fill_shop()
	_fill_pilots()
	_fill_stats()
	_fill_map()


func _hint(text: String) -> void:
	info_label.text = text


func _fill_workshop() -> void:
	UI.clear(workshop_box)
	for slot in GameData.SLOT_ORDER:
		workshop_box.add_child(UI.label(GameData.PARTS[slot]["title"], 19, UI.ACCENT))
		var grid = GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 6)
		grid.add_theme_constant_override("v_separation", 6)
		workshop_box.add_child(grid)
		for part in GameData.PARTS[slot]["items"]:
			var equipped = Save.data["build"][slot] == part["id"]
			var owned = Save.owns(part["id"])
			var status = "установлено" if equipped else ("куплено — поставить" if owned else "купить: %d" % part["price"])
			var b = UI.button("%s\n%s" % [part["name"], status], _on_part.bind(slot, part["id"]), 15)
			b.custom_minimum_size = Vector2(212, 58)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			if equipped:
				b.add_theme_stylebox_override("normal", UI.flat(Color(0.2, 0.36, 0.25), 8, 10, UI.ACCENT))
				b.add_theme_stylebox_override("hover", UI.flat(Color(0.24, 0.42, 0.3), 8, 10, UI.ACCENT))
			elif not owned and Save.coins() < part["price"]:
				b.add_theme_color_override("font_color", Color(0.85, 0.45, 0.4))
			b.mouse_entered.connect(_hint.bind("%s — %s" % [part["name"], part["desc"]]))
			grid.add_child(b)


func _on_part(slot: String, id: String) -> void:
	var part = GameData.find_part(slot, id)
	if not Save.owns(id):
		if Save.coins() < part["price"]:
			_hint("Не хватает монет на «%s». Сбивай врагов, чтобы заработать!" % part["name"])
			return
		Save.add_coins(-int(part["price"]))
		Save.data["owned"][id] = true
		_hint("Куплено: %s" % part["name"])
	Save.data["build"][slot] = id
	Save.save_game()
	refresh.call_deferred()


func _fill_shop() -> void:
	UI.clear(shop_box)
	shop_box.add_child(UI.label("Прокачки действуют на любой самолёт.", 15, UI.MUTED))
	for u in GameData.UPGRADES:
		var lvl = Save.upgrade_level(u["id"])
		var row = HBoxContainer.new()
		shop_box.add_child(row)
		var col = VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(col)
		col.add_child(UI.label(u["name"], 18))
		col.add_child(UI.label(u["desc"], 13, UI.MUTED))
		var pb = UI.bar(UI.ACCENT, GameData.MAX_UPGRADE, 8)
		pb.value = lvl
		col.add_child(pb)
		var txt = "МАКС" if lvl >= GameData.MAX_UPGRADE else "%d" % GameData.upgrade_price(u, lvl)
		var b = UI.button(txt, _on_upgrade.bind(u["id"]), 16)
		b.custom_minimum_size = Vector2(110, 52)
		b.disabled = lvl >= GameData.MAX_UPGRADE
		row.add_child(b)
		shop_box.add_child(HSeparator.new())


func _on_upgrade(id: String) -> void:
	for u in GameData.UPGRADES:
		if u["id"] != id:
			continue
		var lvl = Save.upgrade_level(id)
		var price = GameData.upgrade_price(u, lvl)
		if lvl >= GameData.MAX_UPGRADE:
			return
		if Save.coins() < price:
			_hint("Не хватает монет на «%s»." % u["name"])
			return
		Save.add_coins(-price)
		Save.data["upgrades"][id] = lvl + 1
		Save.save_game()
		_hint("%s: уровень %d" % [u["name"], lvl + 1])
	refresh.call_deferred()


func _fill_pilots() -> void:
	UI.clear(pilots_box)
	for p in GameData.PILOTS:
		var row = HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		pilots_box.add_child(row)
		var sw = ColorRect.new()
		sw.color = p["color"]
		sw.custom_minimum_size = Vector2(44, 44)
		row.add_child(sw)
		var col = VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(col)
		col.add_child(UI.label("%s — %s" % [p["name"], p["role"]], 18))
		col.add_child(UI.label(p["perk"], 13, UI.MUTED))
		var owned = Save.data["pilots"].has(p["id"])
		var selected = Save.data["pilot"] == p["id"]
		var txt = "В кабине" if selected else ("Выбрать" if owned else "%d" % p["price"])
		var b = UI.button(txt, _on_pilot.bind(p["id"]), 16)
		b.custom_minimum_size = Vector2(110, 48)
		b.disabled = selected
		row.add_child(b)


func _on_pilot(id: String) -> void:
	var p = GameData.find_pilot(id)
	if not Save.data["pilots"].has(id):
		if Save.coins() < p["price"]:
			_hint("Не хватает монет, чтобы нанять пилота %s." % p["name"])
			return
		Save.add_coins(-int(p["price"]))
		Save.data["pilots"][id] = true
	Save.data["pilot"] = id
	Save.save_game()
	_hint("В кабине: %s (%s)" % [p["name"], p["perk"]])
	refresh.call_deferred()


func _fill_stats() -> void:
	UI.clear(stats_box)
	var s = Save.compute_stats()
	_stat("Прочность", "%d" % s["hp"], s["hp"] / 400.0, Color("e05a4f"))
	_stat("Скорость", "%d" % s["speed"], (s["speed"] - 60.0) / 90.0, Color("5fa8d3"))
	_stat("Манёвренность", "%.2f" % s["turn"], s["turn"] / 2.2, Color("81b29a"))
	_stat("Аккумулятор", "%d" % s["battery"], s["battery"] / 400.0, Color("f2c14e"))
	_stat("Расход энергии", "%.2f" % s["drain"], s["drain"] / 2.0, Color("e0a04f"))
	stats_box.add_child(HSeparator.new())
	var names = {"gun": "Пушка", "rockets": "Ракеты", "turret": "Турель"}
	for slot in GameData.WEAPON_SLOTS:
		var w = s["weapons"][slot]
		if w == null:
			stats_box.add_child(UI.label("%s: нет" % names[slot], 15, UI.MUTED))
		else:
			var wl = UI.label("%s: урон %d, магазин %d,\nзапас %d, перезарядка %.1f с" % [names[slot], w["dmg"], w["mag"], w["reserve"], w["reload"]], 14)
			stats_box.add_child(wl)
	var p = Save.pilot()
	stats_box.add_child(HSeparator.new())
	var pl = UI.label("Пилот: %s — %s" % [p["name"], p["perk"]], 15, p["color"])
	pl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stats_box.add_child(pl)


func _stat(title: String, value: String, frac: float, color: Color) -> void:
	var row = HBoxContainer.new()
	var l = UI.label(title, 15)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	row.add_child(UI.label(value, 15, color))
	stats_box.add_child(row)
	var b = UI.bar(color, 1.0, 8)
	b.value = clamp(frac, 0.03, 1.0)
	stats_box.add_child(b)


# --- Карта мира -------------------------------------------------------------------

func _build_map(box: VBoxContainer) -> void:
	box.add_child(UI.label("Выбери зону для вылета:", 16, UI.MUTED))
	map_area = Panel.new()
	map_area.custom_minimum_size = Vector2(440, 320)
	map_area.add_theme_stylebox_override("panel", UI.flat(Color("1d5a85"), 12, 0, Color("3d8ec2")))
	box.add_child(map_area)
	zone_info = UI.label("", 15)
	zone_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(zone_info)
	box.add_child(UI.big_button("ВЫЛЕТ В ЗОНУ", _on_launch))


func _fill_map() -> void:
	UI.clear(map_area)
	var w = 440.0
	var h = 320.0
	var rng = RandomNumberGenerator.new()
	rng.seed = 5
	# Острова-декорации
	for i in 18:
		var isl = Panel.new()
		var r = rng.randf_range(6, 16)
		isl.add_theme_stylebox_override("panel", UI.flat(Color("d8c38f"), int(r), 0, Color("5e9e4f")))
		isl.size = Vector2(r * 2, r * 1.5)
		isl.position = Vector2(rng.randf_range(10, w - 40), rng.randf_range(10, h - 40))
		isl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		map_area.add_child(isl)
	var base = UI.label("База", 13, Color.WHITE)
	base.position = Vector2(14, h - 28)
	map_area.add_child(base)
	for z in GameData.ZONES:
		var unlocked = Save.data["zones"].has(z["id"])
		var selected = Save.data["zone"] == z["id"]
		var stars = ""
		for i in int(z["diff"]):
			stars += "*"
		var b = UI.button("%s %s" % [z["name"], stars] if unlocked else "Закрыто", _on_zone.bind(z["id"]), 14)
		b.disabled = not unlocked
		b.position = Vector2(z["pos"].x * w - 70, z["pos"].y * h - 20)
		b.custom_minimum_size = Vector2(140, 40)
		if selected:
			b.add_theme_stylebox_override("normal", UI.flat(Color("d9822b"), 8, 8, Color.WHITE))
		map_area.add_child(b)
	var zz = Save.zone()
	zone_info.text = "%s — сложность %d\n%s\nВрагов в небе: до %d · Союзников: %d · Награда x%.1f" % [zz["name"], zz["diff"], zz["desc"], zz["max_enemies"], zz["allies"], zz["reward"]]


func _on_zone(id: String) -> void:
	Save.data["zone"] = id
	Save.save_game()
	refresh.call_deferred()


func _on_launch() -> void:
	launch_requested.emit()


func _on_sens(v: float) -> void:
	Save.data["mouse_sens"] = v
	Save.save_game()


func _on_reset() -> void:
	Save.reset()
	refresh.call_deferred()
