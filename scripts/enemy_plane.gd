extends Node3D
## Вражеский бот: догоняет игрока, стреляет очередями, уворачивается,
## не даёт себе упасть в воду. У штурмовиков есть турель.

var world
var type_id = "drone"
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

var fire_cd = 0.0
var burst = 0
var turret_cd = 0.0
var evade_t = 0.0
var evade_dir = Vector3.ZERO
var think_t = 0.0
var flash_t = 0.0


func setup(w, id: String, pos: Vector3, diff_mult: float) -> void:
	world = w
	type_id = id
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
	var to = world.player.global_position - pos
	to.y = 0.0
	if to.length() > 1.0:
		global_basis = Basis.looking_at(to.normalized(), Vector3.UP)
	fire_cd = randf_range(1.0, 3.0)


func forward() -> Vector3:
	return -global_basis.z


func _process(delta: float) -> void:
	if not alive:
		return
	var p = world.player
	var pos = global_position
	var to = p.global_position - pos
	var dist = to.length()
	var fwd = forward()
	var desired = fwd
	var aim = p.global_position

	if evade_t > 0.0:
		evade_t -= delta
		desired = evade_dir
	elif p.alive:
		var t = dist / 400.0
		aim = p.global_position + p.velocity * t
		desired = (aim - pos).normalized()
		if dist < 55.0:
			evade_t = randf_range(1.5, 3.0)
			evade_dir = (-to.normalized() + Vector3(randf_range(-1, 1), randf_range(0.2, 0.8), randf_range(-1, 1))).normalized()
	else:
		desired = (fwd + Vector3(0.3, 0.0, 0.0)).normalized()

	# Не врезаться в воду, острова и не улетать в космос
	if pos.y < 80.0:
		desired += Vector3.UP * (80.0 - pos.y) / 25.0
	if pos.y > 600.0:
		desired += Vector3.DOWN
	var ahead = pos + fwd * 90.0
	if world.terrain_hit(ahead, 25.0):
		desired += Vector3.UP * 3.0
	desired = desired.normalized()
	desired.y = clamp(desired.y, -0.85, 0.85)
	desired = desired.normalized()

	# Плавный поворот с ограниченной скоростью
	var cur_q = global_basis.get_rotation_quaternion()
	var target_q = Basis.looking_at(desired, Vector3.UP).get_rotation_quaternion()
	var ang = cur_q.angle_to(target_q)
	if ang > 0.0001:
		var step = cfg["turn"] * delta
		global_basis = Basis(cur_q.slerp(target_q, min(1.0, step / ang)))
	var new_fwd = forward()
	var turn_sign = fwd.cross(new_fwd).y / max(delta, 0.001)
	info["body"].rotation.z = lerp(info["body"].rotation.z, clamp(turn_sign * 1.4, -1.1, 1.1), 3.0 * delta)

	speed = cfg["speed"] * (1.0 - new_fwd.y * 0.3)
	velocity = new_fwd * speed
	global_position += velocity * delta
	PlaneBuilder.spin_props(model, 40.0, delta)

	if world.terrain_hit(global_position, 0.5):
		die(false)
		return

	# Стрельба очередями, если игрок в прицеле
	fire_cd -= delta
	if p.alive and dist < cfg["range"] and fire_cd <= 0.0:
		var aim_dir = (aim - pos).normalized()
		if new_fwd.dot(aim_dir) > 0.985:
			_shoot(new_fwd)
			burst += 1
			fire_cd = 1.0 / cfg["rate"]
			if burst >= 8:
				burst = 0
				fire_cd = randf_range(1.0, 2.0)

	if cfg["turret"] and info["turret"] != null and p.alive:
		turret_cd -= delta
		if dist < 320.0:
			var taim = p.global_position + p.velocity * (dist / 380.0)
			var tpos = info["turret"].global_position
			info["turret"].look_at(taim, Vector3.UP)
			if turret_cd <= 0.0:
				turret_cd = 0.22
				var d = _spread((taim - tpos).normalized(), 0.035)
				world.spawn_bullet(tpos + d * 1.6, d * 380.0 + velocity, cfg["dmg"] * 0.8 * dmg_mult, "enemy", false)

	if flash_t > 0.0:
		flash_t -= delta
		model.scale = Vector3.ONE * (1.0 + flash_t * 0.3)


func _shoot(fwd: Vector3) -> void:
	var muzzles = info["muzzles"]
	var m: Vector3 = muzzles[burst % muzzles.size()]
	var pos = model.global_transform * m
	var dir = _spread(fwd, 0.02)
	world.spawn_bullet(pos, dir * 400.0 + velocity, cfg["dmg"] * dmg_mult, "enemy", false)


func _spread(dir: Vector3, amount: float) -> Vector3:
	return (dir + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * amount).normalized()


func take_damage(d: float) -> void:
	if not alive:
		return
	hp -= d
	flash_t = 0.15
	if hp <= 0.0:
		die(true)


func die(by_player: bool) -> void:
	if not alive:
		return
	alive = false
	world.explode(global_position, 2.2)
	world.on_enemy_killed(self, by_player)
	queue_free()
