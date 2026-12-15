extends Control
## Верстак: собираешь самолёт из купленных деталей.
## Слева — склад, справа — конструкция: корпус, секции, крылья (и где они стоят),
## двигатель, батарея и что поставить в каждую точку крепления.

signal changed
signal closed
signal highlight(mount)

var stock_box: VBoxContainer
var design_box: VBoxContainer
var stats_box: VBoxContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var left = PanelContainer.new()
	left.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	left.offset_left = 16
	left.offset_right = 380
	left.offset_top = 70
	left.offset_bottom = -16
	add_child(left)
	var ls = ScrollContainer.new()
	ls.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(ls)
	stock_box = VBoxContainer.new()
	stock_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ls.add_child(stock_box)

	var right = PanelContainer.new()
	right.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	right.offset_left = -470
	right.offset_right = -16
	right.offset_top = 70
	right.offset_bottom = -16
	add_child(right)
	var rs = ScrollContainer.new()
	rs.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(rs)
	var rv = VBoxContainer.new()
	rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rv.add_theme_constant_override("separation", 6)
	rs.add_child(rv)
	design_box = VBoxContainer.new()
	design_box.add_theme_constant_override("separation", 6)
	rv.add_child(design_box)
	rv.add_child(HSeparator.new())
	stats_box = VBoxContainer.new()
	rv.add_child(stats_box)

	var title = UI.label("ВЕРСТАК — собери свой самолёт", 26, UI.ACCENT)
	title.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	title.grow_horizontal = Control.GROW_DIRECTION_BOTH
	title.offset_top = 16
	add_child(title)
	var done = UI.big_button("ГОТОВО (Esc)", func(): closed.emit())
	done.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	done.grow_horizontal = Control.GROW_DIRECTION_BOTH
	done.grow_vertical = Control.GROW_DIRECTION_BEGIN
	done.offset_bottom = -20
	done.custom_minimum_size = Vector2(300, 60)
	add_child(done)
	refresh()


func refresh() -> void:
	_fill_stock()
	_fill_design()
	_fill_stats()


func _fill_stock() -> void:
	UI.clear(stock_box)
	stock_box.add_child(UI.label("Склад", 22, UI.ACCENT))
	stock_box.add_child(UI.label("Купить детали — на ноутбуке (КрутоМаркет).", 13, UI.MUTED))
	for cat in GameData.CATEGORIES:
		var any = false
		for p in GameData.PARTS[cat]:
			var n = Save.count(p["id"])
			if n <= 0:
				continue
			if not any:
				stock_box.add_child(UI.label(GameData.CATEGORY_TITLES[cat], 17, UI.TEXT))
				any = true
			var free = Save.free_count(p["id"])
			var txt = "  %s  x%d" % [p["name"], n]
			if cat in ["weapon", "section"]:
				txt += "  (свободно %d)" % free
			var l = UI.label(txt, 15, UI.MUTED if free <= 0 and cat == "weapon" else UI.TEXT)
			l.tooltip_text = p["desc"]
			l.mouse_filter = Control.MOUSE_FILTER_PASS
			stock_box.add_child(l)


func _option(items: Array, current: String, cb: Callable) -> OptionButton:
	var o = OptionButton.new()
	for i in items.size():
		o.add_item(items[i][1])
		o.set_item_metadata(i, items[i][0])
		if items[i][0] == current:
			o.select(i)
	o.item_selected.connect(func(idx): cb.call(o.get_item_metadata(idx)))
	o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return o


func _row(title: String, ctrl: Control) -> HBoxContainer:
	var h = HBoxContainer.new()
	var l = UI.label(title, 15)
	l.custom_minimum_size = Vector2(150, 0)
	h.add_child(l)
	h.add_child(ctrl)
	return h


func _owned(cat: String) -> Array:
	var out = []
	for p in GameData.PARTS[cat]:
		if Save.owns(p["id"]):
			out.append([p["id"], p["name"]])
	return out


func _fill_design() -> void:
	UI.clear(design_box)
	var b = Save.data["build"]
	design_box.add_child(UI.label("Конструкция", 22, UI.ACCENT))
	design_box.add_child(_row("Корпус", _option(_owned("fuselage"), b["fuselage"], _set_part.bind("fuselage"))))
	# Секции корпуса
	var sec = HBoxContainer.new()
	var minus = UI.button(" - ", _sections.bind(-1), 18)
	var plus = UI.button(" + ", _sections.bind(1), 18)
	var sl = UI.label("  %d  (куплено %d)  " % [int(b["length"]), Save.count("sec")], 16)
	sec.add_child(minus)
	sec.add_child(sl)
	sec.add_child(plus)
	minus.disabled = int(b["length"]) <= 0
	plus.disabled = int(b["length"]) >= Save.count("sec")
	design_box.add_child(_row("Длина корпуса", sec))
	design_box.add_child(_row("Крылья", _option(_owned("wings"), b["wings"], _set_part.bind("wings"))))
	var wp = HBoxContainer.new()
	for k in GameData.WING_POSITIONS:
		var wb = UI.button(GameData.WING_POSITIONS[k], _set_part.bind(k, "wing_pos"), 14)
		if b["wing_pos"] == k:
			wb.add_theme_stylebox_override("normal", UI.flat(Color(0.2, 0.36, 0.25), 8, 8, UI.ACCENT))
		wp.add_child(wb)
	design_box.add_child(_row("Где крылья", wp))
	design_box.add_child(_row("Двигатель", _option(_owned("engine"), b["engine"], _set_part.bind("engine"))))
	design_box.add_child(_row("Аккумулятор", _option(_owned("battery"), b["battery"], _set_part.bind("battery"))))
	design_box.add_child(HSeparator.new())
	design_box.add_child(UI.label("Точки крепления оружия", 19, UI.ACCENT))
	design_box.add_child(UI.label("Наведи на строку — точка подсветится на самолёте.", 13, UI.MUTED))
	for m in GameData.MOUNTS:
		var cur = b["mounts"].get(m["id"], "")
		var items = [["", "— пусто —"]]
		for p in GameData.PARTS["weapon"]:
			var w = p["weapon"]
			if not (w["kind"] in m["kinds"]):
				continue
			if p["id"] == cur or Save.free_count(p["id"], m["id"]) > 0:
				items.append([p["id"], p["name"]])
		var o = _option(items, cur, _set_mount.bind(m["id"]))
		var row = _row(m["name"], o)
		row.mouse_entered.connect(func(): highlight.emit(m["id"]))
		o.mouse_entered.connect(func(): highlight.emit(m["id"]))
		design_box.add_child(row)
		var kinds = []
		for k in m["kinds"]:
			kinds.append({"gun": "пушка", "rocket": "ракеты", "turret": "турель"}[k])
		design_box.add_child(UI.label("      можно: " + ", ".join(kinds), 12, UI.MUTED))


func _fill_stats() -> void:
	UI.clear(stats_box)
	var s = Save.compute_stats()
	stats_box.add_child(UI.label("Характеристики", 19, UI.ACCENT))
	var lines = [
		["Прочность", "%d" % s["hp"], s["hp"] / 600.0, Color("e05a4f")],
		["Скорость", "%d" % s["speed"], (s["speed"] - 60.0) / 110.0, Color("5fa8d3")],
		["Манёвренность", "%.2f" % s["turn"], s["turn"] / 2.2, Color("81b29a")],
		["Аккумулятор", "%d" % s["battery"], s["battery"] / 400.0, Color("f2c14e")],
		["Урон в секунду", "%d" % s["dps"], s["dps"] / 400.0, Color("e0a04f")],
		["Сила самолёта", "%.1f" % s["power"], s["power"] / 3.0, Color("a78bfa")],
	]
	for ln in lines:
		var h = HBoxContainer.new()
		var l = UI.label(ln[0], 15)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(l)
		h.add_child(UI.label(ln[1], 15, ln[3]))
		stats_box.add_child(h)
		var bar = UI.bar(ln[3], 1.0, 7)
		bar.value = clamp(ln[2], 0.03, 1.0)
		stats_box.add_child(bar)
	if s["water"]:
		stats_box.add_child(UI.label("Умеет садиться на воду!", 15, Color("5fa8d3")))
	stats_box.add_child(UI.label("Чем сильнее самолёт, тем злее враги.", 13, UI.MUTED))


func _set_part(value, key: String) -> void:
	Save.data["build"][key] = value
	_after_change()


func _set_mount(value, mount: String) -> void:
	if value == "":
		Save.data["build"]["mounts"].erase(mount)
	else:
		Save.data["build"]["mounts"][mount] = value
	highlight.emit(mount)
	_after_change()


func _sections(d: int) -> void:
	var b = Save.data["build"]
	b["length"] = clamp(int(b["length"]) + d, 0, min(GameData.MAX_SECTIONS, Save.count("sec")))
	_after_change()


func _after_change() -> void:
	Sfx.play("click")
	Save.save_game()
	changed.emit()
	refresh.call_deferred()
