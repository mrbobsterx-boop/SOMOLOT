extends Node3D
## Самолёт игрока: аркадная физика полёта, батарея, оружие с магазинами
## и перезарядкой, автоматическая турель.

var world
var stats: Dictionary
var model: Node3D
var info: Dictionary

var speed = 75.0
var throttle = 0.75
var hp = 100.0
var max_hp = 100.0
var battery = 100.0
var max_battery = 100.0
var velocity = Vector3.ZERO
var alive = true
var hit_radius = 4.0
var in_repair = false
var out_of_bounds = false

## slot -> {cfg, mag, reserve, max_reserve, reloading, reload_t, cooldown}
var weapons = {}
var muzzle_i = 0
var rocket_side = 0


func setup(w, s: Dictionary) -> void:
	world = w
	stats = s
	model = PlaneBuilder.build(Save.data["build"], null, Save.pilot()["color"])
	add_child(model)
	info = model.get_meta("info")
	max_hp = float(stats["hp"])
	hp = max_hp
	max_battery = float(stats["battery"])
	battery = max_battery
	hit_radius = max(info["len"], info["span"]) * 0.42
	for slot in GameData.WEAPON_SLOTS:
		var cfg = stats["weapons"][slot]
		if cfg == null:
			continue
		weapons[slot] = {
			"cfg": cfg, "mag": int(cfg["mag"]), "reserve": int(cfg["reserve"]), "max_reserve": int(cfg["reserve"]),
			"reloading": false, "reload_t": 0.0, "cooldown": 0.0,
		}


func forward() -> Vector3:
	return -global_basis.z


func _process(delta: float) -> void:
	if not alive:
		return
	_fly(delta)
	_update_weapons(delta)
	if Input.is_action_pressed("fire_gun"):
		fire_gun()
	if Input.is_action_pressed("fire_rocket"):
		fire_rocket()
	if Input.is_action_just_pressed("reload"):
		start_reload("gun")
		start_reload("rockets")
		start_reload("turret")
	_auto_turret(delta)
	_check_world(delta)


func _fly(delta: float) -> void:
	var pitch = Input.get_axis("pitch_down", "pitch_up")
	if Save.data["invert_pitch"]:
		pitch = -pitch
	var roll = Input.get_axis("roll_left", "roll_right")
	var yaw = Input.get_axis("yaw_left", "yaw_right")
	throttle = clamp(throttle + Input.get_axis("throttle_down", "throttle_up") * 0.6 * delta, 0.0, 1.0)

	var turn: float = stats["turn"]
	var authority = clamp(speed / 65.0, 0.25, 1.2)
	rotate_object_local(Vector3.RIGHT, pitch * 1.2 * turn * authority * delta)
	rotate_object_local(Vector3.FORWARD, roll * 2.6 * turn * authority * delta)
	rotate_object_local(Vector3.UP, -yaw * 0.6 * turn * authority * delta)
	# Креном самолёт поворачивает (как настоящий), а без ручки — сам выравнивается
	var bank = global_basis.x.y
	rotate(Vector3.UP, bank * 0.9 * turn * authority * delta)
	if abs(roll) < 0.1 and global_basis.y.y > 0.0:
		rotate_object_local(Vector3.FORWARD, bank * 1.4 * delta)
	transform.basis = transform.basis.orthonormalized()

	var fwd = forward()
	var powered = battery > 0.0
	if powered:
		var target = stats["speed"] * (0.3 + 0.7 * throttle)
		var rate = 14.0 * stats["accel"] if speed < target else 6.0
		speed = move_toward(speed, target, rate * delta)
		battery = max(0.0, battery - throttle * stats["drain"] * 0.55 * delta)
		if battery <= 0.0:
			world.hud.message("Батарея разряжена! Планируй к базе", 3.0)
	else:
		speed = move_toward(speed, 0.0, 3.0 * delta)
	# Пикирование разгоняет, набор высоты тормозит
	speed = clamp(speed - fwd.y * 22.0 * delta, 0.0, stats["speed"] * 1.6)

	var stall = 38.0 / stats["lift"]
	var sink = 0.0
	if speed < stall:
		var k = (stall - speed) / stall
		sink = k * 30.0
		rotate(global_basis.x, -k * 0.8 * delta)
	velocity = fwd * speed + Vector3.DOWN * sink
	global_position += velocity * delta

	var prop_rate = (10.0 + throttle * 45.0) if powered else speed * 0.15
	PlaneBuilder.spin_props(model, prop_rate, delta)


func _check_world(delta: float) -> void:
	if world.terrain_hit(global_position, 1.0):
		world.hud.message("Столкновение!", 2.0)
		take_damage(99999.0)
		return
	var flat = Vector2(global_position.x, global_position.z)
	out_of_bounds = flat.length() > world.MAP_RADIUS
	if out_of_bounds:
		take_damage(6.0 * delta)
	if global_position.y > world.CEILING:
		global_position.y = world.CEILING
		rotate(global_basis.x, -0.6 * delta)
	in_repair = world.in_repair_zone(global_position)
	if in_repair:
		hp = min(max_hp, hp + max_hp * 0.08 * delta)
		battery = min(max_battery, battery + max_battery * 0.12 * delta)
		for slot in weapons:
			var w = weapons[slot]
			w["reserve"] = min(w["max_reserve"], w["reserve"] + max(1.0, w["max_reserve"] * 0.1 * delta))


# --- Оружие ---------------------------------------------------------------

func _update_weapons(delta: float) -> void:
	for slot in weapons:
		var w = weapons[slot]
		w["cooldown"] -= delta
		if w["reloading"]:
			w["reload_t"] -= delta
			if w["reload_t"] <= 0.0:
				var need = int(w["cfg"]["mag"]) - int(w["mag"])
				var take = min(need, int(w["reserve"]))
				w["mag"] += take
				w["reserve"] -= take
				w["reloading"] = false
		elif w["mag"] <= 0 and w["reserve"] > 0:
			start_reload(slot)
	# Видимые ракеты под крыльями
	if weapons.has("rockets"):
		var shown = int(weapons["rockets"]["mag"])
		for i in info["rockets"].size():
			info["rockets"][i].visible = i < shown


func start_reload(slot: String) -> void:
	if not weapons.has(slot):
		return
	var w = weapons[slot]
	if w["reloading"] or w["reserve"] <= 0 or w["mag"] >= int(w["cfg"]["mag"]):
		return
	w["reloading"] = true
	w["reload_t"] = w["cfg"]["reload"]
	if slot != "turret":
		world.hud.message("Перезарядка...", w["cfg"]["reload"])


func _can_fire(slot: String) -> bool:
	if not weapons.has(slot):
		return false
	var w = weapons[slot]
	if w["reloading"] or w["cooldown"] > 0.0:
		return false
	if w["mag"] <= 0:
		if w["reserve"] <= 0 and slot != "turret":
			world.hud.message("Нет боеприпасов! Лети на базу (зелёное кольцо)", 1.0)
		return false
	return true


func fire_gun() -> void:
	if not _can_fire("gun"):
		return
	var w = weapons["gun"]
	var cfg = w["cfg"]
	w["cooldown"] = 1.0 / cfg["rate"]
	w["mag"] -= 1
	var muzzles = info["muzzles"]
	var m: Vector3 = muzzles[muzzle_i % muzzles.size()]
	muzzle_i += 1
	var pos = model.global_transform * m
	# Пули сходятся в точке в 250 м впереди
	var aim_point = global_position + forward() * 250.0
	var dir = (aim_point - pos).normalized()
	dir = _spread(dir, cfg["spread"])
	world.spawn_bullet(pos, dir * cfg["speed"] + velocity, cfg["dmg"], "player", cfg["big"])


func fire_rocket() -> void:
	if not _can_fire("rockets"):
		return
	var w = weapons["rockets"]
	var cfg = w["cfg"]
	w["cooldown"] = 1.0 / cfg["rate"]
	w["mag"] -= 1
	var idx = int(w["mag"])
	var pos = global_position + global_basis.y * -1.0
	if idx < info["rockets"].size():
		pos = info["rockets"][idx].global_position
	var target = null
	if cfg["homing"] > 0.0:
		target = world.find_target(global_position, forward(), 0.8, 1400.0)
	world.spawn_rocket(pos, forward() * (speed + 20.0), cfg, "player", target)


func _auto_turret(delta: float) -> void:
	if not weapons.has("turret") or info["turret"] == null:
		return
	var w = weapons["turret"]
	var cfg = w["cfg"]
	var tnode: Node3D = info["turret"]
	var best = null
	var best_d = cfg["range"]
	for e in world.enemies:
		if not is_instance_valid(e) or not e.alive:
			continue
		var to = e.global_position - global_position
		var d = to.length()
		if d > best_d:
			continue
		if not cfg["full"] and forward().dot(to / d) > 0.2:
			continue
		best = e
		best_d = d
	if best == null:
		return
	var t = best_d / cfg["speed"]
	var aim = best.global_position + best.velocity * t
	var pos = tnode.global_position
	if pos.distance_to(aim) < 1.0:
		return
	var up = Vector3.UP if abs((aim - pos).normalized().y) < 0.98 else Vector3.FORWARD
	tnode.look_at(aim, up)
	if _can_fire("turret"):
		w["cooldown"] = 1.0 / cfg["rate"]
		w["mag"] -= 1
		var dir = _spread((aim - pos).normalized(), cfg["spread"])
		world.spawn_bullet(pos + dir * 1.6, dir * cfg["speed"] + velocity, cfg["dmg"], "player", false)


func _spread(dir: Vector3, amount: float) -> Vector3:
	var r = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * amount
	return (dir + r).normalized()


func take_damage(d: float) -> void:
	if not alive:
		return
	hp -= d
	if d < 50000.0 and world.hud:
		world.hud.hit_flash()
	if hp <= 0.0:
		hp = 0.0
		alive = false
		model.visible = false
		world.explode(global_position, 3.0)
		world.on_player_dead()
