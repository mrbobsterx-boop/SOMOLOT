extends PanelContainer
## Магазин на ноутбуке — сайт «КрутоМаркет» в браузере.
## Поиск, категории, фильтры, сортировка и список товаров с кнопкой «Купить сейчас».

signal closed
signal bought

const PAGE_BG = Color(1, 1, 1)
const INK = Color(0.1, 0.1, 0.12)
const GREY = Color(0.42, 0.44, 0.48)
const LINK = Color(0.1, 0.1, 0.12)
const BLUE = Color("3665f3")

var search: LineEdit
var list_box: VBoxContainer
var result_label: Label
var wallet_label: Label
var toast: Label
var toast_t = 0.0
var sort_opt: OptionButton
var cat_filter = ""
var only_mine = false
var price_max = 0
var chip_cat: Button
var chip_price: Button
var chip_mine: Button
var chip_count: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	offset_left = 40
	offset_top = 30
	offset_right = -40
	offset_bottom = -30
	add_theme_stylebox_override("panel", UI.flat(Color(0.86, 0.88, 0.9), 12, 0))
	var root = VBoxContainer.new()
	root.add_theme_constant_override("separation", 0)
	add_child(root)
	root.add_child(_browser_chrome())
	toast = _txt("", 18, Color.WHITE)
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.add_theme_stylebox_override("normal", UI.flat(Color(0.12, 0.55, 0.3), 0, 10))
	toast.visible = false
	root.add_child(toast)
	var page = PanelContainer.new()
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_theme_stylebox_override("panel", UI.flat(PAGE_BG, 0, 0))
	root.add_child(page)
	var scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(scroll)
	var margin = MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 60)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 30)
	scroll.add_child(margin)
	var col = VBoxContainer.new()
	col.add_theme_constant_override("separation", 16)
	margin.add_child(col)
	col.add_child(_header())
	col.add_child(_category_tiles())
	col.add_child(_chips())
	var line = HBoxContainer.new()
	result_label = _txt("", 17, INK)
	result_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(result_label)
	line.add_child(_txt("Сортировать:", 16, INK))
	sort_opt = OptionButton.new()
	for t in ["Лучшие результаты", "Цена: сначала дешёвые", "Цена: сначала дорогие", "По названию"]:
		sort_opt.add_item(t)
	sort_opt.item_selected.connect(func(_i): refresh())
	_light_button(sort_opt)
	line.add_child(sort_opt)
	col.add_child(line)
	col.add_child(_hline())
	list_box = VBoxContainer.new()
	list_box.add_theme_constant_override("separation", 6)
	col.add_child(list_box)
	refresh()


# --- Внешний вид браузера ---------------------------------------------------

func _browser_chrome() -> Control:
	var bar = PanelContainer.new()
	bar.add_theme_stylebox_override("panel", UI.flat(Color(0.55, 0.75, 0.5), 0, 8))
	var v = VBoxContainer.new()
	bar.add_child(v)
	var tabs = HBoxContainer.new()
	v.add_child(tabs)
	var tab = PanelContainer.new()
	tab.add_theme_stylebox_override("panel", UI.flat(Color(0.86, 0.94, 0.84), 8, 8))
	tab.add_child(_txt("  КрутоМаркет — запчасти для самолётов     x", 15, INK))
	tabs.add_child(tab)
	tabs.add_child(_txt("   +", 20, INK))
	var sp = Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.add_child(sp)
	var close_b = UI.button("  Закрыть ноутбук (Esc)  ", func(): closed.emit(), 15)
	tabs.add_child(close_b)
	var addr_row = HBoxContainer.new()
	v.add_child(addr_row)
	addr_row.add_child(_txt("  <   >   C   ", 18, INK))
	var addr = PanelContainer.new()
	addr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	addr.add_theme_stylebox_override("panel", UI.flat(Color(0.96, 0.97, 0.96), 16, 6))
	addr.add_child(_txt("  krutomarket.sky/b/zapchasti-dlya-samolyotov?sort=best&dostavka=angar", 15, INK))
	addr_row.add_child(addr)
	return bar


func _header() -> Control:
	var h = HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	var logo = HBoxContainer.new()
	logo.add_theme_constant_override("separation", 0)
	var colors = [Color("ff6b1a"), Color("7b3fe4"), Color("16a6a0"), Color("ff6b1a"), Color("7b3fe4")]
	var word = "крутомаркет"
	for i in word.length():
		logo.add_child(_txt(word[i], 40, colors[(i / 2) % colors.size()]))
	h.add_child(logo)
	search = LineEdit.new()
	search.placeholder_text = "Искать: пушка, крылья, ракеты..."
	search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search.custom_minimum_size = Vector2(0, 46)
	search.add_theme_stylebox_override("normal", UI.flat(Color.WHITE, 23, 14, Color(0.2, 0.2, 0.22)))
	search.add_theme_stylebox_override("focus", UI.flat(Color.WHITE, 23, 14, BLUE))
	search.add_theme_color_override("font_color", INK)
	search.add_theme_color_override("font_placeholder_color", GREY)
	search.add_theme_font_size_override("font_size", 17)
	search.text_changed.connect(func(_t): refresh())
	h.add_child(search)
	var find = UI.button("   Найти   ", refresh, 18)
	find.add_theme_stylebox_override("normal", UI.flat(BLUE, 23, 10))
	find.add_theme_stylebox_override("hover", UI.flat(BLUE.lightened(0.15), 23, 10))
	h.add_child(find)
	wallet_label = _txt("", 18, INK)
	h.add_child(wallet_label)
	return h


func _category_tiles() -> Control:
	var h = HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	for cat in ["", "fuselage", "wings", "engine", "battery", "weapon", "section", "upgrade"]:
		var v = VBoxContainer.new()
		var tile = Button.new()
		tile.custom_minimum_size = Vector2(118, 86)
		tile.add_theme_stylebox_override("normal", UI.flat(Color(0.95, 0.95, 0.96), 14, 6))
		tile.add_theme_stylebox_override("hover", UI.flat(Color(0.9, 0.91, 0.93), 14, 6))
		tile.add_theme_stylebox_override("pressed", UI.flat(Color(0.85, 0.86, 0.9), 14, 6))
		tile.pressed.connect(_set_cat.bind(cat))
		var icon = ItemIcon.new()
		icon.category = cat if cat != "" else "all"
		icon.item_id = ""
		icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_child(icon)
		v.add_child(tile)
		v.add_child(_txt(GameData.CATEGORY_TITLES.get(cat, "Всё"), 15, INK))
		h.add_child(v)
	return h


func _chips() -> Control:
	var h = HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	chip_count = _chip("", func(): _reset_filters())
	h.add_child(chip_count)
	chip_cat = _chip("", func(): _cycle_cat())
	h.add_child(chip_cat)
	chip_price = _chip("", func(): _cycle_price())
	h.add_child(chip_price)
	h.add_child(_chip("Состояние: Новое", func(): _show_toast("Тут всё новое. Почти.")))
	h.add_child(_chip("Доставка: в ангар", func(): _show_toast("Доставка бесплатная — дроном прямо на склад!")))
	chip_mine = _chip("", _toggle_mine)
	h.add_child(chip_mine)
	return h


func _chip(text: String, cb: Callable) -> Button:
	var b = Button.new()
	b.text = text
	b.pressed.connect(cb)
	b.add_theme_font_size_override("font_size", 15)
	b.add_theme_stylebox_override("normal", UI.flat(Color.WHITE, 18, 10, Color(0.55, 0.57, 0.6)))
	b.add_theme_stylebox_override("hover", UI.flat(Color(0.95, 0.95, 0.96), 18, 10, INK))
	b.add_theme_stylebox_override("pressed", UI.flat(Color(0.9, 0.9, 0.92), 18, 10, INK))
	b.add_theme_color_override("font_color", INK)
	b.add_theme_color_override("font_hover_color", INK)
	b.add_theme_color_override("font_pressed_color", INK)
	return b


func _chip_active(b: Button, on: bool) -> void:
	var bg = INK if on else Color.WHITE
	var fg = Color.WHITE if on else INK
	b.add_theme_stylebox_override("normal", UI.flat(bg, 18, 10, Color(0.55, 0.57, 0.6)))
	b.add_theme_stylebox_override("hover", UI.flat(bg.lightened(0.15) if on else Color(0.95, 0.95, 0.96), 18, 10, INK))
	b.add_theme_color_override("font_color", fg)
	b.add_theme_color_override("font_hover_color", fg)


func _txt(t: String, size: int, color: Color) -> Label:
	return UI.label(t, size, color)


func _hline() -> Control:
	var r = ColorRect.new()
	r.color = Color(0.88, 0.88, 0.9)
	r.custom_minimum_size = Vector2(0, 1)
	return r


func _light_button(b: Button) -> void:
	b.add_theme_stylebox_override("normal", UI.flat(Color.WHITE, 8, 8))
	b.add_theme_stylebox_override("hover", UI.flat(Color(0.95, 0.95, 0.96), 8, 8))
	b.add_theme_color_override("font_color", INK)
	b.add_theme_color_override("font_hover_color", INK)


# --- Фильтры ---------------------------------------------------------------

func _set_cat(cat: String) -> void:
	Sfx.play("click")
	cat_filter = cat
	refresh()


func _cycle_cat() -> void:
	var cats = ["", "fuselage", "wings", "engine", "battery", "weapon", "section", "upgrade"]
	cat_filter = cats[(cats.find(cat_filter) + 1) % cats.size()]
	refresh()


func _cycle_price() -> void:
	var steps = [0, 500, 1000, 2000]
	price_max = steps[(steps.find(price_max) + 1) % steps.size()]
	refresh()


func _toggle_mine() -> void:
	only_mine = not only_mine
	refresh()


func _reset_filters() -> void:
	cat_filter = ""
	price_max = 0
	only_mine = false
	search.text = ""
	refresh()


func _show_toast(t: String) -> void:
	toast.text = "  " + t + "  "
	toast.visible = true
	toast_t = 3.0


func _process(delta: float) -> void:
	if toast_t > 0.0:
		toast_t -= delta
		if toast_t <= 0.0:
			toast.visible = false


# --- Товары -----------------------------------------------------------------

func _listings() -> Array:
	var out = []
	for cat in GameData.CATEGORIES:
		for p in GameData.PARTS[cat]:
			if p["price"] <= 0 and cat != "weapon":
				continue
			out.append({"id": p["id"], "cat": cat, "name": p["name"], "desc": p["desc"], "price": int(p["price"]), "item": p})
	for u in GameData.UPGRADES:
		var lvl = Save.upgrade_level(u["id"])
		var maxed = lvl >= GameData.MAX_UPGRADE
		out.append({"id": u["id"], "cat": "upgrade", "name": "%s — уровень %d" % [u["name"], min(lvl + 1, GameData.MAX_UPGRADE)],
			"desc": u["desc"], "price": 0 if maxed else GameData.upgrade_price(u, lvl), "upgrade": u, "maxed": maxed})
	return out


func refresh() -> void:
	if list_box == null:
		return
	wallet_label.text = "Кошелёк: %d монет" % Save.coins()
	var q = search.text.strip_edges().to_lower()
	var items = []
	for l in _listings():
		if cat_filter != "" and l["cat"] != cat_filter:
			continue
		if price_max > 0 and l["price"] > price_max:
			continue
		if only_mine and Save.count(l["id"]) <= 0:
			continue
		if q != "" and not (l["name"].to_lower().contains(q) or l["desc"].to_lower().contains(q)):
			continue
		items.append(l)
	match sort_opt.selected:
		1:
			items.sort_custom(func(a, b): return a["price"] < b["price"])
		2:
			items.sort_custom(func(a, b): return a["price"] > b["price"])
		3:
			items.sort_custom(func(a, b): return a["name"] < b["name"])
	var nf = int(cat_filter != "") + int(price_max > 0) + int(only_mine) + int(q != "")
	chip_count.text = "Фильтров: %d  x" % nf
	_chip_active(chip_count, nf > 0)
	chip_cat.text = "Категория: %s" % GameData.CATEGORY_TITLES.get(cat_filter, "Всё")
	_chip_active(chip_cat, cat_filter != "")
	chip_price.text = "Цена: %s" % ("любая" if price_max == 0 else "до %d" % price_max)
	_chip_active(chip_price, price_max > 0)
	chip_mine.text = "Есть у меня"
	_chip_active(chip_mine, only_mine)
	result_label.text = "%d результатов" % items.size()
	UI.clear(list_box)
	for l in items:
		list_box.add_child(_row(l))
		list_box.add_child(_hline())


func _row(l: Dictionary) -> Control:
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	var pic = PanelContainer.new()
	pic.custom_minimum_size = Vector2(200, 170)
	pic.add_theme_stylebox_override("panel", UI.flat(Color(0.95, 0.95, 0.96), 14, 0))
	var icon = ItemIcon.new()
	icon.category = l["cat"]
	icon.item_id = l["id"]
	pic.add_child(icon)
	row.add_child(pic)
	var info = VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 4)
	row.add_child(info)
	var watchers = (abs(hash(l["id"])) % 9) + 1
	if watchers > 3:
		var badge = _txt(" %d НАБЛЮДАЮТ " % watchers, 12, Color("d0021b"))
		badge.add_theme_stylebox_override("normal", UI.flat(Color.WHITE, 9, 3, Color("d0021b")))
		badge.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		info.add_child(badge)
	info.add_child(_txt(l["name"] + " | Доставка дроном!", 19, LINK))
	var cat_name = GameData.CATEGORY_TITLES.get(l["cat"], "")
	info.add_child(_txt("Новое - %s - Продавец: Дядя Вася" % cat_name, 15, GREY))
	var desc = _txt(l["desc"], 15, GREY)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(desc)
	var price_text = "МАКСИМУМ" if l.get("maxed", false) else "%d монет" % l["price"]
	if l["price"] == 0 and not l.get("maxed", false):
		price_text = "Бесплатно"
	info.add_child(_txt(price_text, 24, INK))
	info.add_child(_txt("Бесплатная доставка в ангар", 15, GREY))
	var rating = 4.0 + float(abs(hash(l["id"] + "r")) % 10) / 10.0
	var badge2 = _txt(" A+ ", 14, Color.WHITE)
	badge2.add_theme_stylebox_override("normal", UI.flat(Color("1e9e4a"), 4, 2))
	var hb = HBoxContainer.new()
	hb.add_child(badge2)
	hb.add_child(_txt("  Рейтинг %.1f из 5  -  Проверено механиком" % rating, 14, Color("1e6fd9")))
	info.add_child(hb)
	var have = Save.count(l["id"])
	var status = ""
	var can_buy = true
	if l["cat"] == "upgrade":
		var lvl = Save.upgrade_level(l["id"])
		status = "Твой уровень: %d из %d" % [lvl, GameData.MAX_UPGRADE]
		can_buy = not l.get("maxed", false)
	elif l["cat"] in ["fuselage", "wings", "engine", "battery"]:
		if have > 0:
			status = "Уже есть у тебя — поставь на верстаке"
			can_buy = false
	elif l["cat"] == "section":
		status = "У тебя: %d из %d" % [have, GameData.MAX_SECTIONS]
		can_buy = have < GameData.MAX_SECTIONS
	else:
		status = "У тебя на складе: %d шт (на самолёте: %d)" % [have, Save.used(l["id"])]
	if status != "":
		info.add_child(_txt(status, 14, Color("6b4fd8")))
	var buy_col = VBoxContainer.new()
	buy_col.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(buy_col)
	var b = UI.button("Купить сейчас", _buy.bind(l), 17)
	b.custom_minimum_size = Vector2(190, 48)
	b.add_theme_stylebox_override("normal", UI.flat(BLUE, 24, 10))
	b.add_theme_stylebox_override("hover", UI.flat(BLUE.lightened(0.15), 24, 10))
	b.add_theme_stylebox_override("disabled", UI.flat(Color(0.8, 0.82, 0.86), 24, 10))
	b.disabled = not can_buy
	buy_col.add_child(b)
	return row


func _buy(l: Dictionary) -> void:
	var price = int(l["price"])
	if Save.coins() < price:
		Sfx.play("error")
		_show_toast("Не хватает монет! Нужно %d, у тебя %d." % [price, Save.coins()])
		return
	Save.add_coins(-price)
	if l["cat"] == "upgrade":
		Save.data["upgrades"][l["id"]] = Save.upgrade_level(l["id"]) + 1
		_show_toast("Прокачано: %s" % l["upgrade"]["name"])
	else:
		Save.add_item(l["id"])
		_show_toast("Куплено: %s! Лежит на складе — поставь на верстаке (E)." % l["name"])
	Save.save_game()
	Sfx.play("buy")
	bought.emit()
	refresh.call_deferred()


## Рисованная картинка товара.
class ItemIcon extends Control:
	var category = "all"
	var item_id = ""

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(100, 70)

	func _draw() -> void:
		var c = size * 0.5
		var s = min(size.x, size.y) * 0.33
		var dark = Color(0.2, 0.22, 0.26)
		var col = Color("5fa8d3")
		var item = GameData.find_item(item_id) if item_id != "" else {}
		if item.has("model") and item["model"].has("color"):
			col = item["model"]["color"]
		match category:
			"fuselage", "all":
				draw_rect(Rect2(c - Vector2(s * 1.2, s * 0.25), Vector2(s * 2.4, s * 0.5)), col)
				draw_circle(c - Vector2(s * 1.2, 0), s * 0.25, col)
				draw_colored_polygon(PackedVector2Array([c + Vector2(s * 0.9, -s * 0.2), c + Vector2(s * 1.3, -s * 0.8), c + Vector2(s * 1.3, 0)]), col.darkened(0.3))
				draw_circle(c + Vector2(-s * 0.4, -s * 0.22), s * 0.2, Color(0.6, 0.85, 1.0))
				if category == "all":
					draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.2, 0), c + Vector2(s * 0.2, 0), c + Vector2(0, s * 1.0), c + Vector2(-s * 0.5, s * 1.0)]), col.darkened(0.15))
			"wings":
				var sw = 0.0
				if item.has("model"):
					sw = item["model"]["sweep"] * 0.2
				draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 1.4, s * (0.1 + sw)), c + Vector2(0, -s * 0.4), c + Vector2(s * 1.4, s * (0.1 + sw)), c + Vector2(s * 1.4, s * (0.4 + sw)), c + Vector2(0, s * 0.3), c + Vector2(-s * 1.4, s * (0.4 + sw))]), Color("8aa35a"))
			"engine":
				if item_id == "j_jet":
					draw_rect(Rect2(c - Vector2(s * 0.9, s * 0.4), Vector2(s * 1.4, s * 0.8)), dark)
					draw_colored_polygon(PackedVector2Array([c + Vector2(s * 0.5, -s * 0.3), c + Vector2(s * 1.5, 0), c + Vector2(s * 0.5, s * 0.3)]), Color(1.0, 0.55, 0.15))
				else:
					var blades = 2
					if item.has("model"):
						blades = int(item["model"].get("blades", 2))
					for i in blades:
						var a = TAU * i / blades
						draw_line(c, c + Vector2(cos(a), sin(a)) * s * 1.1, dark, s * 0.25)
					draw_circle(c, s * 0.25, Color("d33f2f"))
			"battery":
				draw_rect(Rect2(c - Vector2(s * 0.6, s * 0.9), Vector2(s * 1.2, s * 1.8)), dark)
				draw_rect(Rect2(c - Vector2(s * 0.25, s * 1.1), Vector2(s * 0.5, s * 0.2)), dark)
				draw_rect(Rect2(c - Vector2(s * 0.45, s * 0.1), Vector2(s * 0.9, s * 0.85)), Color("f2c14e"))
			"section":
				draw_rect(Rect2(c - Vector2(s * 1.1, s * 0.4), Vector2(s * 2.2, s * 0.8)), col.darkened(0.1))
				for i in 3:
					draw_rect(Rect2(c + Vector2(-s * 0.9 + i * s * 0.7, -s * 0.45), Vector2(s * 0.12, s * 0.9)), dark)
			"upgrade":
				draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s), c + Vector2(s * 0.8, 0), c + Vector2(s * 0.3, 0), c + Vector2(s * 0.3, s), c + Vector2(-s * 0.3, s), c + Vector2(-s * 0.3, 0), c + Vector2(-s * 0.8, 0)]), Color("1e9e4a"))
			"weapon":
				var kind = item.get("weapon", {}).get("kind", "gun") if not item.is_empty() else "gun"
				if kind == "gun":
					draw_rect(Rect2(c - Vector2(s * 0.6, s * 0.3), Vector2(s * 0.9, s * 0.6)), dark)
					var n = 2 if item_id == "g_twin" else 1
					for i in n:
						var y = 0.0 if n == 1 else (i - 0.5) * s * 0.35
						draw_rect(Rect2(c + Vector2(s * 0.3, y - s * 0.07), Vector2(s * 1.1, s * (0.2 if item_id == "g_cannon" else 0.14))), dark)
				elif kind == "rocket":
					for i in 2:
						var y = (i - 0.5) * s * 0.6
						draw_rect(Rect2(c + Vector2(-s * 1.0, y - s * 0.15), Vector2(s * 1.7, s * 0.3)), Color(0.92, 0.9, 0.85))
						draw_colored_polygon(PackedVector2Array([c + Vector2(s * 0.7, y - s * 0.15), c + Vector2(s * 1.1, y), c + Vector2(s * 0.7, y + s * 0.15)]), Color("d33f2f"))
				else:
					draw_circle(c + Vector2(0, s * 0.2), s * 0.6, Color(0.6, 0.85, 1.0))
					draw_rect(Rect2(c + Vector2(-s * 0.7, s * 0.2), Vector2(s * 1.4, s * 0.5)), dark)
					draw_line(c, c + Vector2(s * 1.1, -s * 0.5), dark, s * 0.15)
