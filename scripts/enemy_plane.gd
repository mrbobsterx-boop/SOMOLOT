extends Node3D
## Бот-самолёт. team = "enemy" (враг) или "ally" (союзник).
## Сам выбирает ближайшую цель из чужой команды, догоняет, стреляет очередями,
## уворачивается и не даёт себе упасть в воду. У штурмовиков есть турель.

var world
var type_id = "drone"
var team = "enemy"
var cfg: Dictionary
var model: Node3D
var info: Dictionary
var hp = 40.0
var max_hp = 40.0
var speed = 70.0
var velocity = Vector3.ZERO
var alive = true
var hit_radius = 4.0
var dmg_mult = 1.0

var target = null
var retarget_t = 0.0
var patrol_point = Vector3.ZERO
var fire_cd = 0.0
var burst = 0
var turret_cd = 0.0
var evade_t = 0.0
var evade_dir = Vector3.ZERO
var flash_t = 0.0


func setup(w, id: String, pos: Vector3, diff_mult: float, bot_team: String = "enemy") -> void:
	world = w
	type_id = id
	team = bot_team
	cfg = GameData.ENEMIES[id]
	model = PlaneBuilder.build(cfg["build"], cfg["color"])
	add_child(model)
	info = model.get_meta("info")
	max_hp = cfg["hp"] * diff_mult
	hp = max_hp
	dmg_mult = diff_mult
	speed = cfg["speed"]
	hit_radius = max(info["len"], info["span"]) * 0.45
	global_position = pos
	_new_patrol_point()
	var to = patrol_point - pos
	to.y = 0.0
	if to.length() > 1.0:
		global_basis = Basis.looking_at(to.normalized(), Vector3.UP)
	fire_cd = randf_range(1.0, 3.0)
	retarget_t = randf_range(0.0, 0.5)


func forward() -> Vector3:
	return -global_basis.z


func _new_patrol_point() -> void:
	var ang = randf() * TAU
	var r = randf_range(300.0, world.MAP_RADIUS * 0.6)
	patrol_point = Vector3(cos(ang) * r, randf_range(150.0, 350.0), sin(ang) * r)


func _pick_target() -> void:
	target = null
	var best = INF
	for t in world.targets_for(team):
		if not is_instance_valid(t) or not t.alive:
			continue
		var d = t.global_position.distance_to(global_position)
		# Враги чуть охотнее нападают на игрока
		if t == world.player:
			d *= 0.75
		if d < best and d < 2500.0:
			best = d
			target = t


func _process(delta: float) -> void:
	if not alive:
		return
	retarget_t -= delta
	if retarget_t <= 0.0:
		retarget_t = randf_range(0.8, 1.6)
		_pick_target()
	var pos = global_position
	var fwd = forward()
	var desired = fwd
	var has_target = target != null and is_instance_valid(target) and target.alive
	var dist = 99999.0
	var aim = pos + fwd * 100.0

	if evade_t > 0.0:
		evade_t -= delta
		desired = evade_dir
	elif has_target:
		var to = target.global_position - pos
		dist = to.length()
		aim = target.global_position + target.velocity * (dist / 400.0)
		desired = (aim - pos).normalized()
		if dist < 55.0:
			evade_t = randf_range(1.5, 3.0)
			evade_dir = (-to.normalized() + Vector3(randf_range(-1, 1), randf_range(0.2, 0.8), randf_range(-1, 1))).normalized()
	else:
		if pos.distance_to(patrol_point) < 120.0:
			_new_patrol_point()
		desired = (patrol_point - pos).normalized()

	# Не врезаться в воду, острова и не улетать за край карты
	if pos.y < 80.0:
		desired += Vector3.UP * (80.0 - pos.y) / 25.0
	if pos.y > 600.0:
		desired += Vector3.DOWN
	if Vector2(pos.x, pos.z).length() > world.MAP_RADIUS * 0.9:
		desired += -Vector3(pos.x, 0, pos.z).normalized() * 1.5
	if world.terrain_hit(pos + fwd * 90.0, 25.0):
		desired += Vector3.UP * 3.0
	desired = desired.normalized()
	desired.y = clamp(desired.y, -0.85, 0.85)
	desired = desired.normalized()

	var cur_q = global_basis.get_rotation_quaternion()
	var target_q = Basis.looking_at(desired, Vector3.UP).get_rotation_quaternion()
	var ang = cur_q.angle_to(target_q)
	if ang > 0.0001:
		global_basis = Basis(cur_q.slerp(target_q, min(1.0, cfg["turn"] * delta / ang)))
	var new_fwd = forward()
	var turn_sign = fwd.cross(new_fwd).y / max(delta, 0.001)
	info["body"].rotation.z = lerp(info["body"].rotation.z, clamp(turn_sign * 1.4, -1.1, 1.1), 3.0 * delta)

	speed = cfg["speed"] * (1.0 - new_fwd.y * 0.3)
	velocity = new_fwd * speed
	global_position += velocity * delta
	PlaneBuilder.spin_props(model, 40.0, delta)

	if world.terrain_hit(global_position, 0.5):
		die("")
		return

	# Стрельба очередями, если цель в прицеле
	fire_cd -= delta
	if has_target and dist < cfg["range"] and fire_cd <= 0.0:
		if new_fwd.dot((aim - pos).normalized()) > 0.985:
			_shoot(new_fwd)
			burst += 1
			fire_cd = 1.0 / cfg["rate"]
			if burst >= 8:
				burst = 0
				fire_cd = randf_range(1.0, 2.0)

	if cfg["turret"] and info["turret"] != null and has_target:
		turret_cd -= delta
		if dist < 320.0:
			var taim = target.global_position + target.velocity * (dist / 380.0)
			var tpos = info["turret"].global_position
			if tpos.distance_to(taim) > 1.0:
				info["turret"].look_at(taim, Vector3.UP)
			if turret_cd <= 0.0:
				turret_cd = 0.22
				var d = _spread((taim - tpos).normalized(), 0.035)
				world.spawn_bullet(tpos + d * 1.6, d * 380.0 + velocity, cfg["dmg"] * 0.8 * dmg_mult, team, false)

	if flash_t > 0.0:
		flash_t -= delta
		model.scale = Vector3.ONE * (1.0 + flash_t * 0.3)


func _shoot(fwd: Vector3) -> void:
	var muzzles = info["muzzles"]
	var m: Vector3 = muzzles[burst % muzzles.size()]
	var pos = model.global_transform * m
	var dir = _spread(fwd, 0.02)
	world.spawn_bullet(pos, dir * 400.0 + velocity, cfg["dmg"] * dmg_mult, team, false)


func _spread(dir: Vector3, amount: float) -> Vector3:
	return (dir + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * amount).normalized()


func take_damage(d: float, from_team: String = "") -> void:
	if not alive:
		return
	hp -= d
	flash_t = 0.15
	if hp <= 0.0:
		die(from_team)


func die(by_team: String) -> void:
	if not alive:
		return
	alive = false
	world.explode(global_position, 2.2)
	world.on_bot_killed(self, by_team)
	queue_free()
