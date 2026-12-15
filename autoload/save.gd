extends Node
## Сохранение прогресса и расчёт характеристик самолёта.
## inv — сколько штук каждой детали у тебя есть (купленные детали лежат на складе),
## build — как собран самолёт: корпус, секции, крылья, двигатель, батарея
## и что стоит в каждой точке крепления (mounts).

const PATH = "user://somolot_save.json"

var data: Dictionary = {}


func _ready() -> void:
	load_game()


func default_build() -> Dictionary:
	return {
		"fuselage": "fus_scout", "length": 0, "wings": "w_straight", "wing_pos": "mid",
		"engine": "p_2", "battery": "b_s", "mounts": {"nose": "g_mg"},
	}


func defaults() -> Dictionary:
	return {
		"version": 3,
		"coins": 600,
		"inv": {"fus_scout": 1, "w_straight": 1, "p_2": 1, "b_s": 1, "g_mg": 1},
		"build": default_build(),
		"pilots": {"pl_max": true},
		"pilot": "pl_max",
		"upgrades": {},
		"zones": {"z_coast": true},
		"zone": "z_coast",
		"mouse_sens": 1.0,
		"music_vol": 0.6,
		"sfx_vol": 0.8,
		"jenya_gift": false,
		"kills": 0,
		"wins": 0,
	}


func load_game() -> void:
	data = defaults()
	if FileAccess.file_exists(PATH):
		var f = FileAccess.open(PATH, FileAccess.READ)
		var parsed = JSON.parse_string(f.get_as_text())
		if typeof(parsed) == TYPE_DICTIONARY:
			if int(parsed.get("version", 1)) < 3:
				parsed = _migrate(parsed)
			data.merge(parsed, true)
	_sanitize()


## Перенос старого сохранения (прошлые версии игры) на новую систему.
func _migrate(old: Dictionary) -> Dictionary:
	var inv = {}
	var owned = old.get("owned", {})
	var rename = {"t_rear": "t_turret", "t_dorsal": "t_heavy"}
	for id in owned:
		var nid = rename.get(id, id)
		if nid in ["r_none", "t_none"]:
			continue
		inv[nid] = 2 if nid.begins_with("r_") else 1
	for id in ["fus_scout", "w_straight", "p_2", "b_s", "g_mg"]:
		inv[id] = max(1, int(inv.get(id, 0)))
	var ob = old.get("build", {})
	var b = default_build()
	b["fuselage"] = ob.get("fuselage", "fus_scout")
	b["wings"] = ob.get("wings", "w_straight")
	b["engine"] = ob.get("prop", "p_2")
	b["battery"] = ob.get("battery", "b_s")
	var mounts = {"nose": ob.get("gun", "g_mg")}
	var r = ob.get("rockets", "r_none")
	if r != "r_none":
		mounts["wing_l"] = r
		mounts["wing_r"] = r
	var t = rename.get(ob.get("turret", "t_none"), "")
	if t != "":
		mounts["top"] = t
	b["mounts"] = mounts
	var out = old.duplicate()
	out.erase("owned")
	out.erase("invert_pitch")
	out["inv"] = inv
	out["build"] = b
	out["version"] = 3
	return out


func _sanitize() -> void:
	var b = data["build"]
	for k in default_build():
		if not b.has(k):
			b[k] = default_build()[k]
	b["length"] = int(b["length"])
	for k in data["inv"]:
		data["inv"][k] = int(data["inv"][k])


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


func count(id: String) -> int:
	return int(data["inv"].get(id, 0))


func owns(id: String) -> bool:
	return count(id) > 0


func add_item(id: String, n: int = 1) -> void:
	data["inv"][id] = count(id) + n


## Сколько штук предмета уже стоит на самолёте (в точках крепления / секциях).
func used(id: String, except_mount: String = "") -> int:
	var b = data["build"]
	if id == "sec":
		return int(b["length"])
	var n = 0
	for m in b["mounts"]:
		if m != except_mount and b["mounts"][m] == id:
			n += 1
	return n


func free_count(id: String, except_mount: String = "") -> int:
	return count(id) - used(id, except_mount)


func upgrade_level(id: String) -> int:
	return int(data["upgrades"].get(id, 0))


func pilot() -> Dictionary:
	return GameData.find_pilot(data["pilot"])


func zone() -> Dictionary:
	return GameData.find_zone(data["zone"])


## Итоговые характеристики: корпус + секции + крылья + двигатель + батарея + оружие
## + прокачки + перк пилота.
func compute_stats(build: Dictionary = {}, with_bonuses: bool = true) -> Dictionary:
	if build.is_empty():
		build = data["build"]
	var s = {"hp": 0.0, "mass": 0.0, "speed": 92.0, "accel": 1.0, "turn": 1.0, "lift": 1.0, "battery": 0.0, "drain": 1.0, "water": false}
	var parts = {
		"fuselage": GameData.find_part("fuselage", build.get("fuselage", "")),
		"wings": GameData.find_part("wings", build.get("wings", "")),
		"engine": GameData.find_part("engine", build.get("engine", "")),
		"battery": GameData.find_part("battery", build.get("battery", "")),
	}
	for key in parts:
		var st = parts[key].get("stats", {})
		s["hp"] += st.get("hp", 0)
		s["mass"] += st.get("mass", 0)
		s["speed"] += st.get("speed", 0)
		s["battery"] += st.get("battery", 0)
		s["drain"] += st.get("drain", 0)
		s["turn"] *= st.get("turn", 1.0)
		s["lift"] *= st.get("lift", 1.0)
		s["accel"] *= st.get("accel", 1.0)
		if st.get("water", 0):
			s["water"] = true
	var length = int(build.get("length", 0))
	s["hp"] *= 1.0 + 0.3 * length
	s["mass"] += 0.12 * length

	var mods = {"hp": 0.0, "turn": 0.0, "reload": 0.0, "dmg": 0.0, "drain": 0.0, "speed": 0.0, "battery": 0.0, "ammo": 0.0}
	if with_bonuses:
		for u in GameData.UPGRADES:
			var lvl = upgrade_level(u["id"])
			for k in u["per"]:
				mods[k] += u["per"][k] * lvl
		var pm = pilot()["mods"]
		for k in pm:
			mods[k] += pm[k]

	# Оружие по точкам крепления
	var weapons = []
	var mounts = build.get("mounts", {})
	for m in GameData.MOUNTS:
		var id = mounts.get(m["id"], "")
		if id == "":
			continue
		var item = GameData.find_item(id)
		if item.is_empty() or not item.has("weapon"):
			continue
		var w = item["weapon"]
		if not (w["kind"] in m["kinds"]):
			continue
		s["mass"] += item.get("stats", {}).get("mass", 0.05)
		var cfg = w.duplicate()
		cfg["dmg"] = w["dmg"] * (1.0 + mods["dmg"])
		cfg["reload"] = max(0.5, w["reload"] * (1.0 + mods["reload"]))
		cfg["reserve"] = int(round(w["reserve"] * (1.0 + mods["ammo"])))
		cfg["item"] = id
		weapons.append({"mount": m["id"], "cfg": cfg})

	var mass = max(0.6, s["mass"])
	s["hp"] = round(s["hp"] * (1.0 + mods["hp"]))
	s["battery"] = round(s["battery"] * (1.0 + mods["battery"]))
	s["drain"] = max(0.3, s["drain"] * (1.0 + mods["drain"]))
	s["turn"] = s["turn"] * (1.0 + mods["turn"]) / sqrt(mass)
	s["accel"] = s["accel"] / mass
	s["speed"] = (s["speed"] + mods["speed"]) / pow(mass, 0.25)
	s["weapons"] = weapons
	s["parts"] = parts
	# Урон в секунду от всего оружия — для оценки силы самолёта
	var dps = 0.0
	for w in weapons:
		var c = w["cfg"]
		if c["kind"] == "rocket":
			dps += c["dmg"] * c["mag"] / (c["mag"] / c["rate"] + c["reload"])
		else:
			dps += c["dmg"] * c["rate"] * (0.5 if c["kind"] == "turret" else 1.0)
	s["dps"] = dps
	# Сила: 1.0 у стартового самолёта. Враги усиливаются вместе с ней.
	s["power"] = sqrt((s["hp"] / 80.0) * max(0.3, dps / 66.0)) * (0.7 + 0.3 * s["speed"] / 100.0)
	return s
