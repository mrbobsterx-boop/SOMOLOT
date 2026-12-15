extends Node3D
## Самолёт игрока. Управление мышью: самолёт летит туда, куда смотрит прицел.
## Оружие стоит в точках крепления: все пушки стреляют по ЛКМ, ракеты — по ПКМ,
## турели стреляют сами. Если сбили — самолёт дымит, крутится и падает.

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
var falling = false
var fall_spin = 3.0
var smoke: CPUParticles3D
var hit_radius = 4.0
var in_repair = false
var on_water = false
var out_of_bounds = false
var low_alt_warning = false
var is_jet = false
var battery_warned = false

## Каждое оружие отдельно: {mount, kind, cfg, mag, reserve, max_reserve, reloading, reload_t, cooldown, muzzle}
var weapons = []
var rocket_i = 0


func setup(w, s: Dictionary) -> void:
	world = w
	stats = s
	model = PlaneBuilder.build(Save.data["build"], null, Save.pilot()["color"])
	add_child(model)
	info = model.get_meta("info")
	is_jet = GameData.find_part("engine", Save.data["build"]["engine"])["model"].get("jet", false)
	max_hp = float(stats["hp"])
	hp = max_hp
	max_battery = float(stats["battery"])
	battery = max_battery
	hit_radius = max(info["len"], info["span"]) * 0.42
	for wpn in stats["weapons"]:
		var cfg = wpn["cfg"]
		var muzzle = info["mount_points"][wpn["mount"]] + Vector3(0, 0, -1.8)
		for g in info["guns"]:
			if g["mount"] == wpn["mount"]:
				muzzle = g["muzzle"]
				break
		weapons.append({
			"mount": wpn["mount"], "kind": cfg["kind"], "cfg": cfg, "mag": int(cfg["mag"]),
			"reserve": int(cfg["reserve"]), "max_reserve": int(cfg["reserve"]),
			"reloading": false, "reload_t": 0.0, "cooldown": randf() * 0.05, "muzzle": muzzle,
		})


func forward() -> Vector3:
	return -global_basis.z


func has_kind(kind: String) -> bool:
	for w in weapons:
		if w["kind"] == kind:
			return true
	return false


func _process(delta: float) -> void:
	if falling:
		_fall(delta)
		return
	if not alive:
		return
	_fly(delta)
	_update_weapons(delta)
	if Input.is_action_pressed("fire_gun"):
		fire_guns()
	if Input.is_action_pressed("fire_rocket"):
		fire_rocket()
	if Input.is_action_just_pressed("reload"):
		for w in weapons:
			start_reload(w)
	_auto_turrets()
	_check_world(delta)
	Sfx.engine("jet" if is_jet else "prop", throttle if battery > 0.0 else 0.05)


func _fly(delta: float) -> void:
	throttle = clamp(throttle + Input.get_axis("throttle_down", "throttle_up") * 0.6 * delta, 0.0, 1.0)

	var desired: Vector3 = (world.aim_point - global_position).normalized()
	low_alt_warning = global_position.y < 35.0 and not stats["water"]
	# Помощник у воды: не даём нырнуть (летающая лодка может садиться)
	var floor_y = 6.0 if stats["water"] else 30.0
	if global_position.y < floor_y and desired.y < 0.15:
		desired.y = 0.15 + (floor_y - global_position.y) / 30.0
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
	var turn_amount = fwd.cross(new_fwd).y / max(delta, 0.001)
	var body: Node3D = info["body"]
	body.rotation.z = lerp(body.rotation.z, clamp(turn_amount * 1.3, -1.25, 1.25), 4.0 * delta)

	var powered = battery > 0.0
	if powered:
		var target = stats["speed"] * (0.3 + 0.7 * throttle)
		var acc = 14.0 * stats["accel"] if speed < target else 6.0
		speed = move_toward(speed, target, acc * delta)
		battery = max(0.0, battery - throttle * stats["drain"] * 0.5 * delta)
		if battery < max_battery * 0.15 and not battery_warned:
			battery_warned = true
			Sfx.play("alarm")
			world.hud.message("Батарея почти села! Лети к зелёному кольцу", 3.0)
		if battery <= 0.0:
			world.hud.message("Батарея разряжена! Планируй к базе", 3.0)
	else:
		speed = move_toward(speed, 0.0, 3.0 * delta)
	if battery > max_battery * 0.3:
		battery_warned = false
	speed = clamp(speed - new_fwd.y * 20.0 * delta, 0.0, stats["speed"] * 1.6)

	var stall = 34.0 / stats["lift"]
	var sink = 0.0
	if speed < stall:
		sink = (stall - speed) / stall * 30.0
	velocity = new_fwd * speed + Vector3.DOWN * sink
	global_position += velocity * delta

	# Летающая лодка: скользит по воде вместо падения
	on_water = false
	if stats["water"] and global_position.y < 3.0 and new_fwd.y > -0.45:
		global_position.y = 3.0
		on_water = true
		speed = move_toward(speed, min(speed, 40.0), 15.0 * delta)
		hp = min(max_hp, hp + max_hp * 0.02 * delta)

	var prop_rate = (10.0 + throttle * 45.0) if powered else speed * 0.15
	PlaneBuilder.spin_props(model, prop_rate, delta)


func _check_world(delta: float) -> void:
	if world.terrain_hit(global_position, 1.0) and not on_water:
		world.hud.message("Столкновение!", 2.0)
		_explode_now()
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
		for w in weapons:
			w["reserve"] = min(w["max_reserve"], w["reserve"] + max(1.0, w["max_reserve"] * 0.12 * delta))


# --- Оружие ---------------------------------------------------------------

func _update_weapons(delta: float) -> void:
	for w in weapons:
		w["cooldown"] -= delta
		if w["reloading"]:
			w["reload_t"] -= delta
			if w["reload_t"] <= 0.0:
				var take = min(int(w["cfg"]["mag"]) - int(w["mag"]), int(w["reserve"]))
				w["mag"] += take
				w["reserve"] -= take
				w["reloading"] = false
		elif w["mag"] <= 0 and w["reserve"] > 0:
			start_reload(w)
		if w["kind"] == "rocket" and info["rockets"].has(w["mount"]):
			var nodes = info["rockets"][w["mount"]]
			for i in nodes.size():
				nodes[i].visible = i < int(w["mag"])


func start_reload(w: Dictionary) -> void:
	if w["reloading"] or w["reserve"] <= 0 or w["mag"] >= int(w["cfg"]["mag"]):
		return
	w["reloading"] = true
	w["reload_t"] = w["cfg"]["reload"]
	if w["kind"] != "turret":
		Sfx.play("reload", 0.7, 1.0, 0.1, 0.3)
		world.hud.message("Перезарядка...", w["cfg"]["reload"])


func _ready_to_fire(w: Dictionary) -> bool:
	return not w["reloading"] and w["cooldown"] <= 0.0 and w["mag"] > 0


## Точка, куда летят пули: упреждение по захваченной цели или центр прицела.
func gun_aim_point(bullet_speed: float) -> Vector3:
	var t = world.locked
	if t != null and is_instance_valid(t) and t.alive:
		var dist = t.global_position.distance_to(global_position)
		return t.global_position + (t.velocity - velocity) * (dist / bullet_speed)
	return world.aim_point_near


func fire_guns() -> void:
	var any_ammo = false
	for w in weapons:
		if w["kind"] != "gun":
			continue
		if w["mag"] > 0 or w["reserve"] > 0:
			any_ammo = true
		if not _ready_to_fire(w):
			continue
		var cfg = w["cfg"]
		w["cooldown"] = 1.0 / cfg["rate"]
		w["mag"] -= 1
		var pos = model.global_transform * w["muzzle"]
		var dir = (gun_aim_point(cfg["speed"]) - pos).normalized()
		if dir.angle_to(forward()) > 0.6:
			dir = forward()
		dir = _spread(dir, cfg["spread"])
		world.spawn_bullet(pos, dir * cfg["speed"] + velocity, cfg["dmg"], team, cfg["big"])
		Sfx.play("cannon" if cfg["big"] else "gun", 0.55, 1.0, 0.1, 0.045)
	if not any_ammo and has_kind("gun"):
		world.hud.message("Нет патронов! Лети на базу (зелёное кольцо)", 1.0)


func fire_rocket() -> void:
	var launchers = []
	for w in weapons:
		if w["kind"] == "rocket" and _ready_to_fire(w):
			launchers.append(w)
	if launchers.is_empty():
		return
	var w = launchers[rocket_i % launchers.size()]
	rocket_i += 1
	# Небольшая общая задержка, чтобы ракеты не вылетали все разом
	for o in weapons:
		if o["kind"] == "rocket":
			o["cooldown"] = max(o["cooldown"], 0.18)
	var cfg = w["cfg"]
	w["cooldown"] = 1.0 / cfg["rate"]
	w["mag"] -= 1
	var pos = model.global_transform * info["mount_points"][w["mount"]]
	var nodes = info["rockets"].get(w["mount"], [])
	var idx = int(w["mag"])
	if idx < nodes.size():
		pos = nodes[idx].global_position
	var target = world.locked
	if target == null:
		target = world.find_target(global_position, forward(), 0.85, 1400.0)
	var dir = (world.aim_point - pos).normalized()
	if dir.angle_to(forward()) > 0.6:
		dir = forward()
	world.spawn_rocket(pos, dir * (speed + 20.0), cfg, team, target)
	Sfx.play("rocket", 0.8)


func _auto_turrets() -> void:
	for w in weapons:
		if w["kind"] != "turret":
			continue
		var tnode = info["turrets"].get(w["mount"])
		if tnode == null:
			continue
		var cfg = w["cfg"]
		var best = null
		var best_d = cfg["range"]
		for e in world.enemies:
			if not is_instance_valid(e) or not e.alive:
				continue
			var d = e.global_position.distance_to(global_position)
			if d < best_d:
				best = e
				best_d = d
		if best == null:
			continue
		var aim = best.global_position + best.velocity * (best_d / cfg["speed"])
		var pos = tnode.global_position
		if pos.distance_to(aim) < 1.0:
			continue
		var up = Vector3.UP if abs((aim - pos).normalized().y) < 0.98 else Vector3.FORWARD
		tnode.look_at(aim, up)
		if _ready_to_fire(w):
			w["cooldown"] = 1.0 / cfg["rate"]
			w["mag"] -= 1
			var dir = _spread((aim - pos).normalized(), cfg["spread"])
			world.spawn_bullet(pos + dir * 1.6, dir * cfg["speed"] + velocity, cfg["dmg"], team, false)
			Sfx.play("gun", 0.3, 1.2, 0.1, 0.08)


func _spread(dir: Vector3, amount: float) -> Vector3:
	var r = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * amount
	return (dir + r).normalized()


# --- Урон и падение ---------------------------------------------------------

func take_damage(d: float, _from_team: String = "", _kind: String = "bullet") -> void:
	if not alive:
		return
	hp -= d
	if world.hud:
		world.hud.hit_flash()
	Sfx.play("hurt", 0.6, 1.0, 0.1, 0.08)
	if hp <= 0.0:
		hp = 0.0
		_start_fall()


func _start_fall() -> void:
	alive = false
	falling = true
	fall_spin = randf_range(2.5, 4.0) * (1.0 if randf() < 0.5 else -1.0)
	smoke = world.make_smoke(true)
	add_child(smoke)
	Sfx.engine("")
	Sfx.play("falling", 0.9)
	world.explode(global_position, 1.2)
	world.hud.message("ПОДБИТ! Падаем!", 3.0)
	world.on_player_hit_down()


func _fall(delta: float) -> void:
	# Крутимся вокруг оси, нос уходит вниз, скорость растёт
	info["body"].rotation.z += fall_spin * delta
	var right = global_basis.x
	if forward().y > -0.85:
		rotate(right, -0.7 * delta)
	speed = min(speed + 12.0 * delta, 160.0)
	velocity = forward() * speed + Vector3.DOWN * 12.0
	global_position += velocity * delta
	PlaneBuilder.spin_props(model, 4.0, delta)
	if world.terrain_hit(global_position, 0.5) or global_position.y < 1.5:
		_explode_now()


func _explode_now() -> void:
	alive = false
	falling = false
	model.visible = false
	if smoke:
		smoke.emitting = false
	Sfx.engine("")
	world.explode(global_position, 3.5)
	world.on_player_dead()
