extends Node3D
## Самолёт игрока. Управление мышью: самолёт сам поворачивает туда,
## куда смотрит прицел (как в «мышином» режиме авиа-игр).
## Батарея, оружие с магазинами и перезарядкой, автоматическая турель.

var world
var stats: Dictionary
var model: Node3D
var info: Dictionary
var team = "player"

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
var low_alt_warning = false

## slot -> {cfg, mag, reserve, max_reserve, reloading, reload_t, cooldown}
var weapons = {}
var muzzle_i = 0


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
	throttle = clamp(throttle + Input.get_axis("throttle_down", "throttle_up") * 0.6 * delta, 0.0, 1.0)

	# Куда хотим лететь — туда, где прицел
	var desired: Vector3 = (world.aim_point - global_position).normalized()
	# Помощник: у самой воды не даём нырнуть
	low_alt_warning = global_position.y < 35.0
	if global_position.y < 30.0 and desired.y < 0.15:
		desired.y = 0.15 + (30.0 - global_position.y) / 30.0
		desired = desired.normalized()
	desired.y = clamp(desired.y, -0.92, 0.92)
	desired = desired.normalized()

	var fwd = forward()
	var authority = clamp(speed / 60.0, 0.35, 1.25)
	var rate = 1.5 * stats["turn"] * authority
	var cur_q = global_basis.get_rotation_quaternion()
	var target_q = Basis.looking_at(desired, Vector3.UP).get_rotation_quaternion()
	var ang = cur_q.angle_to(target_q)
	if ang > 0.0001:
		global_basis = Basis(cur_q.slerp(target_q, min(1.0, rate * delta / ang)))
	var new_fwd = forward()
	# Красивый крен в поворотах (только визуально)
	var turn_amount = fwd.cross(new_fwd).y / max(delta, 0.001)
	var body: Node3D = info["body"]
	body.rotation.z = lerp(body.rotation.z, clamp(turn_amount * 1.3, -1.25, 1.25), 4.0 * delta)

	var powered = battery > 0.0
	if powered:
		var target = stats["speed"] * (0.3 + 0.7 * throttle)
		var acc = 14.0 * stats["accel"] if speed < target else 6.0
		speed = move_toward(speed, target, acc * delta)
		battery = max(0.0, battery - throttle * stats["drain"] * 0.5 * delta)
		if battery <= 0.0:
			world.hud.message("Батарея разряжена! Планируй к базе", 3.0)
	else:
		speed = move_toward(speed, 0.0, 3.0 * delta)
	# Пикирование разгоняет, набор высоты тормозит
	speed = clamp(speed - new_fwd.y * 20.0 * delta, 0.0, stats["speed"] * 1.6)

	var stall = 34.0 / stats["lift"]
	var sink = 0.0
	if speed < stall:
		sink = (stall - speed) / stall * 30.0
	velocity = new_fwd * speed + Vector3.DOWN * sink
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
	in_repair = world.in_repair_zone(global_position)
	if in_repair:
		hp = min(max_hp, hp + max_hp * 0.1 * delta)
		battery = min(max_battery, battery + max_battery * 0.15 * delta)
		for slot in weapons:
			var w = weapons[slot]
			w["reserve"] = min(w["max_reserve"], w["reserve"] + max(1.0, w["max_reserve"] * 0.12 * delta))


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


## Точка, куда летят пули: упреждение по захваченной цели или центр прицела.
func gun_aim_point(bullet_speed: float) -> Vector3:
	var t = world.locked
	if t != null and is_instance_valid(t) and t.alive:
		var dist = t.global_position.distance_to(global_position)
		var time = dist / bullet_speed
		return t.global_position + (t.velocity - velocity) * time
	return world.aim_point_near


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
	var dir = (gun_aim_point(cfg["speed"]) - pos).normalized()
	# Пушка может «довернуть» пули до 35° от носа — так легче попадать
	if dir.angle_to(forward()) > 0.6:
		dir = forward()
	dir = _spread(dir, cfg["spread"])
	world.spawn_bullet(pos, dir * cfg["speed"] + velocity, cfg["dmg"], team, cfg["big"])


func fire_rocket() -> void:
	if not _can_fire("rockets"):
		return
	var w = weapons["rockets"]
	var cfg = w["cfg"]
	w["cooldown"] = 1.0 / cfg["rate"]
	w["mag"] -= 1
	var idx = int(w["mag"])
	var pos = global_position - global_basis.y
	if idx < info["rockets"].size():
		pos = info["rockets"][idx].global_position
	var target = world.locked
	if target == null:
		target = world.find_target(global_position, forward(), 0.85, 1400.0)
	var dir = (world.aim_point - pos).normalized()
	if dir.angle_to(forward()) > 0.6:
		dir = forward()
	world.spawn_rocket(pos, dir * (speed + 20.0), cfg, team, target)


func _auto_turret(_delta: float) -> void:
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
		world.spawn_bullet(pos + dir * 1.6, dir * cfg["speed"] + velocity, cfg["dmg"], team, false)


func _spread(dir: Vector3, amount: float) -> Vector3:
	var r = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * amount
	return (dir + r).normalized()


func take_damage(d: float, _from_team: String = "") -> void:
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
