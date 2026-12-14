extends Node
## Все данные игры: детали самолёта, пилоты, прокачки, зоны карты и враги.
## Чтобы добавить новую деталь — допиши словарь в нужный список PARTS.

const SLOT_ORDER = ["fuselage", "wings", "prop", "battery", "gun", "rockets", "turret"]
const WEAPON_SLOTS = ["gun", "rockets", "turret"]

var PARTS = {
	"fuselage": {"title": "Корпус", "items": [
		{"id": "fus_scout", "name": "Разведчик", "price": 0, "desc": "Лёгкий и быстрый, но хрупкий.",
			"stats": {"hp": 80, "mass": 0.8, "speed": 8}, "model": {"len": 6.0, "rad": 0.55, "color": Color("5fa8d3")}},
		{"id": "fus_fighter", "name": "Истребитель", "price": 400, "desc": "Баланс скорости и прочности.",
			"stats": {"hp": 130, "mass": 1.0, "speed": 4}, "model": {"len": 7.0, "rad": 0.7, "color": Color("8aa35a")}},
		{"id": "fus_heavy", "name": "Штурмовик", "price": 1100, "desc": "Толстая броня, но медленный.",
			"stats": {"hp": 220, "mass": 1.45, "speed": -6}, "model": {"len": 8.0, "rad": 0.95, "color": Color("8c7b6b")}},
	]},
	"wings": {"title": "Крылья", "items": [
		{"id": "w_straight", "name": "Прямые", "price": 0, "desc": "Надёжные, средний поворот.",
			"stats": {"turn": 1.0, "lift": 1.0}, "model": {"span": 9.0, "chord": 1.6, "sweep": 0.0}},
		{"id": "w_swept", "name": "Стреловидные", "price": 500, "desc": "Резкие повороты и плюс к скорости.",
			"stats": {"turn": 1.3, "lift": 0.9, "speed": 6}, "model": {"span": 8.0, "chord": 1.8, "sweep": 1.6}},
		{"id": "w_wide", "name": "Широкие", "price": 650, "desc": "Большая подъёмная сила, экономят батарею.",
			"stats": {"turn": 0.9, "lift": 1.4, "drain": -0.15}, "model": {"span": 12.0, "chord": 2.0, "sweep": 0.3}},
		{"id": "w_delta", "name": "Дельта", "price": 1500, "desc": "Лучшие повороты, но тратят больше энергии.",
			"stats": {"turn": 1.55, "lift": 1.05, "speed": 10, "drain": 0.15}, "model": {"span": 8.5, "chord": 3.6, "sweep": 3.2}},
	]},
	"prop": {"title": "Винты", "items": [
		{"id": "p_2", "name": "2 лопасти", "price": 0, "desc": "Базовый винт.",
			"stats": {"speed": 0, "accel": 1.0}, "model": {"blades": 2, "count": 1}},
		{"id": "p_3", "name": "3 лопасти", "price": 350, "desc": "Разгоняется быстрее.",
			"stats": {"speed": 6, "accel": 1.25}, "model": {"blades": 3, "count": 1}},
		{"id": "p_4", "name": "4 лопасти", "price": 800, "desc": "Сильная тяга.",
			"stats": {"speed": 12, "accel": 1.45, "drain": 0.1}, "model": {"blades": 4, "count": 1}},
		{"id": "p_twin", "name": "Два мотора", "price": 1800, "desc": "Два винта на крыльях. Очень мощно, но много тратят.",
			"stats": {"speed": 20, "accel": 1.8, "drain": 0.3}, "model": {"blades": 3, "count": 2}},
	]},
	"battery": {"title": "Аккумулятор", "items": [
		{"id": "b_s", "name": "Малый 100", "price": 0, "desc": "Хватает на короткий бой.", "stats": {"battery": 100}},
		{"id": "b_m", "name": "Средний 170", "price": 450, "desc": "Дольше в воздухе.", "stats": {"battery": 170, "mass": 0.05}},
		{"id": "b_l", "name": "Большой 260", "price": 1200, "desc": "Очень долго в воздухе.", "stats": {"battery": 260, "mass": 0.12}},
	]},
	"gun": {"title": "Пушка", "items": [
		{"id": "g_mg", "name": "Пулемёт", "price": 0, "desc": "Быстро стреляет, слабый урон.",
			"weapon": {"kind": "gun", "dmg": 6.0, "rate": 11.0, "mag": 60, "reserve": 360, "reload": 2.2, "speed": 420.0, "spread": 0.012, "barrels": 1, "big": false}},
		{"id": "g_twin", "name": "Спаренный пулемёт", "price": 600, "desc": "Два ствола — вдвое больше пуль.",
			"weapon": {"kind": "gun", "dmg": 6.0, "rate": 20.0, "mag": 100, "reserve": 600, "reload": 2.6, "speed": 420.0, "spread": 0.016, "barrels": 2, "big": false}},
		{"id": "g_cannon", "name": "Автопушка", "price": 1400, "desc": "Медленно, но очень больно.",
			"weapon": {"kind": "gun", "dmg": 22.0, "rate": 4.5, "mag": 24, "reserve": 144, "reload": 3.0, "speed": 380.0, "spread": 0.006, "barrels": 1, "big": true}},
	]},
	"rockets": {"title": "Ракеты", "items": [
		{"id": "r_none", "name": "Нет", "price": 0, "desc": "Без ракет.", "weapon": null},
		{"id": "r_pod", "name": "Блок НУР x4", "price": 500, "desc": "4 ракеты, сами летят в цель под прицелом.", "stats": {"mass": 0.08},
			"weapon": {"kind": "rocket", "dmg": 55.0, "rate": 3.0, "mag": 4, "reserve": 12, "reload": 3.5, "speed": 170.0, "homing": 1.6}},
		{"id": "r_homing", "name": "Самонаводящиеся x2", "price": 1600, "desc": "Точные ракеты с сильным наведением и уроном.", "stats": {"mass": 0.1},
			"weapon": {"kind": "rocket", "dmg": 70.0, "rate": 1.5, "mag": 2, "reserve": 8, "reload": 4.5, "speed": 180.0, "homing": 3.2}},
	]},
	"turret": {"title": "Турель", "items": [
		{"id": "t_none", "name": "Нет", "price": 0, "desc": "Задняя полусфера без защиты.", "weapon": null},
		{"id": "t_rear", "name": "Задняя турель", "price": 900, "desc": "Сама стреляет по врагам сзади.", "stats": {"mass": 0.1},
			"weapon": {"kind": "turret", "dmg": 5.0, "rate": 7.0, "mag": 40, "reserve": 240, "reload": 3.0, "speed": 380.0, "spread": 0.03, "range": 260.0, "full": false}},
		{"id": "t_dorsal", "name": "Верхняя турель 360", "price": 2200, "desc": "Крутится во все стороны и стреляет сама.", "stats": {"mass": 0.15},
			"weapon": {"kind": "turret", "dmg": 7.0, "rate": 8.0, "mag": 60, "reserve": 360, "reload": 2.8, "speed": 400.0, "spread": 0.025, "range": 320.0, "full": true}},
	]},
}

var PILOTS = [
	{"id": "pl_max", "name": "Макс", "role": "Ас", "price": 0, "color": Color("f2c14e"), "perk": "+10% к повороту", "mods": {"turn": 0.1}},
	{"id": "pl_ira", "name": "Ира", "role": "Механик", "price": 700, "color": Color("e07a5f"), "perk": "Перезарядка на 35% быстрее", "mods": {"reload": -0.35}},
	{"id": "pl_bor", "name": "Борис", "role": "Танк", "price": 900, "color": Color("81b29a"), "perk": "+25% прочности", "mods": {"hp": 0.25}},
	{"id": "pl_lena", "name": "Лена", "role": "Снайпер", "price": 1100, "color": Color("a78bfa"), "perk": "+20% урона", "mods": {"dmg": 0.2}},
	{"id": "pl_tim", "name": "Тим", "role": "Инженер", "price": 1300, "color": Color("5fa8d3"), "perk": "Батарея тратится на 25% медленнее", "mods": {"drain": -0.25}},
]

const MAX_UPGRADE = 5
var UPGRADES = [
	{"id": "u_engine", "name": "Тюнинг мотора", "desc": "+5 к скорости за уровень", "base": 250, "per": {"speed": 5.0}},
	{"id": "u_armor", "name": "Бронеплиты", "desc": "+12% прочности за уровень", "base": 300, "per": {"hp": 0.12}},
	{"id": "u_cells", "name": "Ячейки батареи", "desc": "+10% ёмкости за уровень", "base": 280, "per": {"battery": 0.1}},
	{"id": "u_ammo", "name": "Боезапас", "desc": "+15% патронов и ракет за уровень", "base": 220, "per": {"ammo": 0.15}},
	{"id": "u_loader", "name": "Быстрый заряжающий", "desc": "-8% времени перезарядки за уровень", "base": 260, "per": {"reload": -0.08}},
	{"id": "u_ailerons", "name": "Элероны", "desc": "+6% манёвренности за уровень", "base": 240, "per": {"turn": 0.06}},
]

## Зоны на карте мира. Враги появляются случайно (spawn — вес каждого типа),
## max_enemies — сколько врагов одновременно, allies — сколько союзников,
## goal — сколько сбить, чтобы открыть следующую зону.
var ZONES = [
	{"id": "z_coast", "name": "Тихая бухта", "diff": 1, "desc": "Дроны и редкие истребители. Для разминки.", "reward": 1.0,
		"islands": 7, "seed": 11, "storm": false, "unlock": "", "pos": Vector2(0.2, 0.66),
		"max_enemies": 4, "allies": 2, "goal": 8, "spawn": {"drone": 6, "fighter": 4}},
	{"id": "z_arch", "name": "Архипелаг", "diff": 2, "desc": "Много островов, истребители и штурмовики.", "reward": 1.5,
		"islands": 20, "seed": 23, "storm": false, "unlock": "z_coast", "pos": Vector2(0.5, 0.36),
		"max_enemies": 6, "allies": 3, "goal": 12, "spawn": {"drone": 2, "fighter": 6, "gunship": 2}},
	{"id": "z_storm", "name": "Штормовой океан", "diff": 3, "desc": "Тяжёлые штурмовики с турелями и вражеские асы.", "reward": 2.2,
		"islands": 6, "seed": 37, "storm": true, "unlock": "z_arch", "pos": Vector2(0.8, 0.6),
		"max_enemies": 8, "allies": 4, "goal": 0, "spawn": {"fighter": 4, "gunship": 3, "ace": 3}},
]

var ENEMIES = {
	"drone": {"name": "Дрон", "hp": 40.0, "speed": 70.0, "turn": 1.1, "dmg": 3.0, "rate": 4.0, "range": 260.0, "reward": 100, "color": Color("9a9a9a"), "turret": false,
		"build": {"fuselage": "fus_scout", "wings": "w_straight", "prop": "p_2", "gun": "g_mg", "rockets": "r_none", "turret": "t_none"}},
	"fighter": {"name": "Истребитель", "hp": 80.0, "speed": 88.0, "turn": 1.4, "dmg": 4.0, "rate": 7.0, "range": 320.0, "reward": 200, "color": Color("b3261e"), "turret": false,
		"build": {"fuselage": "fus_fighter", "wings": "w_swept", "prop": "p_3", "gun": "g_mg", "rockets": "r_none", "turret": "t_none"}},
	"gunship": {"name": "Штурмовик", "hp": 220.0, "speed": 66.0, "turn": 0.8, "dmg": 5.0, "rate": 6.0, "range": 340.0, "reward": 400, "color": Color("4a4e57"), "turret": true,
		"build": {"fuselage": "fus_heavy", "wings": "w_wide", "prop": "p_twin", "gun": "g_cannon", "rockets": "r_pod", "turret": "t_dorsal"}},
	"ace": {"name": "Вражеский ас", "hp": 160.0, "speed": 100.0, "turn": 1.8, "dmg": 6.0, "rate": 9.0, "range": 360.0, "reward": 750, "color": Color("1d1d1d"), "turret": false,
		"build": {"fuselage": "fus_fighter", "wings": "w_delta", "prop": "p_4", "gun": "g_twin", "rockets": "r_none", "turret": "t_none"}},
	"ally": {"name": "Союзник", "hp": 120.0, "speed": 90.0, "turn": 1.4, "dmg": 5.0, "rate": 7.0, "range": 330.0, "reward": 0, "color": Color("2f6fd6"), "turret": false,
		"build": {"fuselage": "fus_fighter", "wings": "w_swept", "prop": "p_3", "gun": "g_mg", "rockets": "r_none", "turret": "t_none"}},
}


func _ready() -> void:
	_setup_input()


func find_part(slot: String, id: String) -> Dictionary:
	for p in PARTS[slot]["items"]:
		if p["id"] == id:
			return p
	return PARTS[slot]["items"][0]


func find_pilot(id: String) -> Dictionary:
	for p in PILOTS:
		if p["id"] == id:
			return p
	return PILOTS[0]


func find_zone(id: String) -> Dictionary:
	for z in ZONES:
		if z["id"] == id:
			return z
	return ZONES[0]


func upgrade_price(u: Dictionary, lvl: int) -> int:
	return int(round(u["base"] * pow(1.6, lvl)))


# --- Управление -------------------------------------------------------------

func _setup_input() -> void:
	# Клавиатура: только WASD и R (+ Esc пауза, M карта). Наведение — мышью.
	var keys = {
		"throttle_up": [KEY_W],
		"throttle_down": [KEY_S],
		"turn_left": [KEY_A],
		"turn_right": [KEY_D],
		"reload": [KEY_R],
		"map": [KEY_M, KEY_TAB],
		"pause": [KEY_ESCAPE],
		"fullscreen": [KEY_F11],
	}
	for action in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.2)
		for k in keys[action]:
			var ev = InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)
	for a in ["fire_gun", "fire_rocket", "look_left", "look_right", "look_up", "look_down"]:
		if not InputMap.has_action(a):
			InputMap.add_action(a, 0.2)
	_add_mouse("fire_gun", MOUSE_BUTTON_LEFT)
	_add_mouse("fire_rocket", MOUSE_BUTTON_RIGHT)
	# Геймпад / Steam Deck: правый стик — прицел, левый — газ и поворот,
	# R2 — пушка, L2 — ракеты, X — перезарядка
	_add_axis("look_left", JOY_AXIS_RIGHT_X, -1.0)
	_add_axis("look_right", JOY_AXIS_RIGHT_X, 1.0)
	_add_axis("look_up", JOY_AXIS_RIGHT_Y, -1.0)
	_add_axis("look_down", JOY_AXIS_RIGHT_Y, 1.0)
	_add_axis("throttle_up", JOY_AXIS_LEFT_Y, -1.0)
	_add_axis("throttle_down", JOY_AXIS_LEFT_Y, 1.0)
	_add_axis("turn_left", JOY_AXIS_LEFT_X, -1.0)
	_add_axis("turn_right", JOY_AXIS_LEFT_X, 1.0)
	_add_axis("fire_gun", JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_add_axis("fire_rocket", JOY_AXIS_TRIGGER_LEFT, 1.0)
	_add_joy("reload", JOY_BUTTON_X)
	_add_joy("map", JOY_BUTTON_BACK)
	_add_joy("pause", JOY_BUTTON_START)


func _add_mouse(action: String, button: int) -> void:
	var ev = InputEventMouseButton.new()
	ev.button_index = button
	InputMap.action_add_event(action, ev)


func _add_axis(action: String, axis: int, value: float) -> void:
	var ev = InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = value
	InputMap.action_add_event(action, ev)


func _add_joy(action: String, button: int) -> void:
	var ev = InputEventJoypadButton.new()
	ev.button_index = button
	InputMap.action_add_event(action, ev)
