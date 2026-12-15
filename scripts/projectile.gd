extends Node3D
## Пуля или ракета. Попадание считается отрезком за кадр,
## чтобы быстрые пули не пролетали сквозь самолёты.

var world
var vel = Vector3.ZERO
var dmg = 5.0
var team = "player"
var life = 2.5
var kind = "bullet"
var target = null
var homing = 0.0
var max_speed = 300.0


func _process(delta: float) -> void:
	life -= delta
	if life <= 0.0:
		_finish(false)
		return
	if kind == "rocket":
		var sp = min(vel.length() + 160.0 * delta, max_speed)
		var dir = vel.normalized()
		if homing > 0.0 and target != null and is_instance_valid(target) and target.alive:
			var want = (target.global_position - global_position).normalized()
			dir = dir.slerp(want, min(1.0, homing * delta)).normalized()
		vel = dir * sp

	var from = global_position
	var to = from + vel * delta
	var targets = world.targets_for(team)
	for t in targets:
		if not is_instance_valid(t) or not t.alive:
			continue
		var extra = 3.0 if kind == "rocket" else 0.6
		if _seg_dist(from, to, t.global_position) < t.hit_radius + extra:
			global_position = t.global_position
			t.take_damage(dmg, team, kind)
			if team == "player":
				Sfx.play("hit", 0.5, 1.0, 0.1, 0.05)
			_finish(true)
			return
	global_position = to
	if vel.length() > 1.0:
		var d = vel.normalized()
		var up = Vector3.UP if abs(d.y) < 0.98 else Vector3.FORWARD
		global_basis = Basis.looking_at(d, up)
	if to.y < 0.5 or world.terrain_hit(to, 0.0):
		_finish(true)


func _seg_dist(a: Vector3, b: Vector3, p: Vector3) -> float:
	var ab = b - a
	var l2 = ab.length_squared()
	if l2 < 0.0001:
		return a.distance_to(p)
	var t = clamp((p - a).dot(ab) / l2, 0.0, 1.0)
	return (a + ab * t).distance_to(p)


func _finish(hit: bool) -> void:
	if kind == "rocket":
		world.explode(global_position, 1.4)
		# Взрывная волна задевает соседей
		for e in world.targets_for(team).duplicate():
			if is_instance_valid(e) and e.alive and e.global_position.distance_to(global_position) < 18.0:
				e.take_damage(dmg * 0.4, team, kind)
	elif hit:
		world.spark(global_position, team == "player")
	queue_free()
