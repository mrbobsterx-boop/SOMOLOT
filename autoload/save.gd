extends Node
## Сохранение прогресса (монеты, купленные детали, прокачки, пилоты)
## и расчёт итоговых характеристик самолёта.

const PATH = "user://somolot_save.json"

var data: Dictionary = {}


func _ready() -> void:
	load_game()


func defaults() -> Dictionary:
	var owned = {}
	var build = {}
	for slot in GameData.SLOT_ORDER:
		var first = GameData.PARTS[slot]["items"][0]["id"]
		owned[first] = true
		build[slot] = first
	return {
		"coins": 600,
		"owned": owned,
		"build": build,
		"pilots": {"pl_max": true},
		"pilot": "pl_max",
		"upgrades": {},
		"zones": {"z_coast": true},
		"zone": "z_coast",
		"invert_pitch": false,
		"kills": 0,
		"wins": 0,
	}


func load_game() -> void:
	data = defaults()
	if FileAccess.file_exists(PATH):
		var f = FileAccess.open(PATH, FileAccess.READ)
		var parsed = JSON.parse_string(f.get_as_text())
		if typeof(parsed) == TYPE_DICTIONARY:
			data.merge(parsed, true)


func save_game() -> void:
	var f = FileAccess.open(PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data, "\t"))


func reset() -> void:
	data = defaults()
	save_game()


func coins() -> int:
	return int(data["coins"])


func add_coins(n: int) -> void:
	data["coins"] = coins() + n


func owns(part_id: String) -> bool:
	return data["owned"].has(part_id)


func upgrade_level(id: String) -> int:
	return int(data["upgrades"].get(id, 0))


func pilot() -> Dictionary:
	return GameData.find_pilot(data["pilot"])


func zone() -> Dictionary:
	return GameData.find_zone(data["zone"])


## Итоговые характеристики самолёта из деталей + прокачек + перка пилота.
func compute_stats(build: Dictionary = {}, with_bonuses: bool = true) -> Dictionary:
	if build.is_empty():
		build = data["build"]
	var s = {"hp": 0.0, "mass": 0.0, "speed": 92.0, "accel": 1.0, "turn": 1.0, "lift": 1.0, "battery": 0.0, "drain": 1.0}
	var parts = {}
	for slot in GameData.SLOT_ORDER:
		var p = GameData.find_part(slot, build.get(slot, ""))
		parts[slot] = p
		var st = p.get("stats", {})
		s["hp"] += st.get("hp", 0)
		s["mass"] += st.get("mass", 0)
		s["speed"] += st.get("speed", 0)
		s["battery"] += st.get("battery", 0)
		s["drain"] += st.get("drain", 0)
		s["turn"] *= st.get("turn", 1.0)
		s["lift"] *= st.get("lift", 1.0)
		s["accel"] *= st.get("accel", 1.0)

	var mods = {"hp": 0.0, "turn": 0.0, "reload": 0.0, "dmg": 0.0, "drain": 0.0, "speed": 0.0, "battery": 0.0, "ammo": 0.0}
	if with_bonuses:
		for u in GameData.UPGRADES:
			var lvl = upgrade_level(u["id"])
			for k in u["per"]:
				mods[k] += u["per"][k] * lvl
		var pm = pilot()["mods"]
		for k in pm:
			mods[k] += pm[k]

	var mass = max(0.6, s["mass"])
	s["hp"] = round(s["hp"] * (1.0 + mods["hp"]))
	s["battery"] = round(s["battery"] * (1.0 + mods["battery"]))
	s["drain"] = max(0.3, s["drain"] * (1.0 + mods["drain"]))
	s["turn"] = s["turn"] * (1.0 + mods["turn"]) / sqrt(mass)
	s["accel"] = s["accel"] / mass
	s["speed"] = (s["speed"] + mods["speed"]) / pow(mass, 0.25)

	var weapons = {}
	for slot in GameData.WEAPON_SLOTS:
		var w = parts[slot].get("weapon")
		if w == null:
			weapons[slot] = null
			continue
		var cfg = w.duplicate()
		cfg["dmg"] = w["dmg"] * (1.0 + mods["dmg"])
		cfg["reload"] = max(0.5, w["reload"] * (1.0 + mods["reload"]))
		cfg["reserve"] = int(round(w["reserve"] * (1.0 + mods["ammo"])))
		weapons[slot] = cfg
	s["weapons"] = weapons
	s["parts"] = parts
	return s
