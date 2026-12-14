extends Node3D
## Полёт: океан, острова, авианосец-база с кольцом ремонта,
## волны вражеских ботов, камера и итоги боя.

signal finished

const PlayerScript = preload("res://scripts/player_plane.gd")
const EnemyScript = preload("res://scripts/enemy_plane.gd")
const ProjectileScript = preload("res://scripts/projectile.gd")
const ExplosionScript = preload("res://scripts/explosion.gd")
const HudScript = preload("res://scripts/hud.gd")
const WaterShader = preload("res://shaders/water.gdshader")

const MAP_RADIUS = 3200.0
const CEILING = 900.0
const REPAIR_RADIUS = 110.0

var zone: Dictionary
var stats: Dictionary
var player
var cam: Camera3D
var cam_mode = 0
var hud
var water: MeshInstance3D
var enemies = []
var islands = []
var base_pos = Vector3.ZERO
var repair_center = Vector3(0, 75, 0)
var repair_ring: MeshInstance3D

var wave = 0
var wave_timer = 4.0
var earned = 0
var kills = 0
var done = false
var diff_mult = 1.0

var bullet_mesh: BoxMesh
var bullet_big_mesh: BoxMesh
var bullet_mat_player: StandardMaterial3D
var bullet_mat_enemy: StandardMaterial3D
var spark_mat: StandardMaterial3D


func _ready() -> void:
	zone = Save.zone()
	stats = Save.compute_stats()
	diff_mult = 1.0 + (int(zone["diff"]) - 1) * 0.25
	_make_shared_resources()
	_build_environment()
	_build_water()
	_build_islands()
	_build_carrier()
	_build_clouds()

	player = PlayerScript.new()
	add_child(player)
	player.process_priority = -10
	player.position = Vector3(0, 70, 240)
	player.setup(self, stats)

	cam = Camera3D.new()
	cam.fov = 72
	cam.near = 0.3
	cam.far = 9000
	add_child(cam)
	cam.current = true
	cam.global_position = player.global_position + Vector3(0, 5, 18)

	hud = HudScript.new()
	add_child(hud)
	hud.setup(self)
	hud.message("Зона: %s. Готовься — враги на подлёте!" % zone["name"], 3.5)
	process_priority = 10


func _make_shared_resources() -> void:
	bullet_mesh = PlaneBuilder.box(Vector3(0.22, 0.22, 4.5))
	bullet_big_mesh = PlaneBuilder.box(Vector3(0.45, 0.45, 5.5))
	bullet_mat_player = _glow(Color(1.0, 0.85, 0.35))
	bullet_mat_enemy = _glow(Color(1.0, 0.3, 0.25))
	spark_mat = _glow(Color(1.0, 0.9, 0.6))


func _glow(c: Color) -> StandardMaterial3D:
	var m = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	return m


# --- Мир --------------------------------------------------------------------------

func _build_environment() -> void:
	var storm = zone["storm"]
	var sky_mat = ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.25, 0.3, 0.38) if storm else Color(0.22, 0.45, 0.8)
	sky_mat.sky_horizon_color = Color(0.5, 0.55, 0.6) if storm else Color(0.7, 0.82, 0.95)
	sky_mat.ground_horizon_color = sky_mat.sky_horizon_color
	sky_mat.ground_bottom_color = Color(0.05, 0.15, 0.25)
	var sky = Sky.new()
	sky.sky_material = sky_mat
	var env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.8
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.fog_enabled = true
	env.fog_light_color = sky_mat.sky_horizon_color
	env.fog_density = 0.0006 if storm else 0.00022
	env.fog_sky_affect = 0.25
	env.glow_enabled = true
	var we = WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun = DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-40), deg_to_rad(35), 0)
	sun.light_energy = 0.6 if storm else 1.2
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 350.0
	add_child(sun)


func _build_water() -> void:
	var pm = PlaneMesh.new()
	pm.size = Vector2(12000, 12000)
	pm.subdivide_width = 260
	pm.subdivide_depth = 260
	var m = ShaderMaterial.new()
	m.shader = WaterShader
	if zone["storm"]:
		m.set_shader_parameter("amplitude", 3.2)
		m.set_shader_parameter("choppy", 1.8)
		m.set_shader_parameter("deep_color", Color(0.03, 0.1, 0.16))
		m.set_shader_parameter("shallow_color", Color(0.12, 0.25, 0.3))
	water = MeshInstance3D.new()
	water.mesh = pm
	water.material_override = m
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)


func _build_islands() -> void:
	var rng = RandomNumberGenerator.new()
	rng.seed = int(zone["seed"])
	var sand = PlaneBuilder.mat(Color("d8c38f"), 0.0, 0.95)
	var grass = PlaneBuilder.mat(Color("4f8f3f"), 0.0, 0.9)
	var rock = PlaneBuilder.mat(Color("7a756d"), 0.0, 0.9)
	var trunk = PlaneBuilder.mat(Color("7a5532"), 0.0, 0.9)
	var leaf = PlaneBuilder.mat(Color("3e9a45"), 0.0, 0.8)
	var tries = 0
	while islands.size() < int(zone["islands"]) and tries < 500:
		tries += 1
		var ang = rng.randf() * TAU
		var dist = rng.randf_range(450.0, 2700.0)
		var c = Vector3(cos(ang) * dist, 0, sin(ang) * dist)
		var r = rng.randf_range(50.0, 160.0)
		var ok = true
		for o in islands:
			if Vector2(o["c"].x - c.x, o["c"].z - c.z).length() < o["r"] + r + 60.0:
				ok = false
				break
		if not ok:
			continue
		var h = rng.randf_range(25.0, 110.0)
		var node = Node3D.new()
		node.position = c
		add_child(node)
		PlaneBuilder.add_mesh(node, PlaneBuilder.cylinder(r * 0.95, r * 1.05, 6.0, 14), sand, Vector3(0, 0.5, 0))
		var hill_mat = rock if h > 80.0 else grass
		PlaneBuilder.add_mesh(node, PlaneBuilder.cylinder(r * 0.12, r * 0.8, h, 8), hill_mat, Vector3(0, h * 0.5 + 3.0, 0), Vector3(0, rng.randf() * TAU, 0))
		if h > 80.0:
			PlaneBuilder.add_mesh(node, PlaneBuilder.cylinder(r * 0.02, r * 0.14, h * 0.15, 8), PlaneBuilder.mat(Color(0.95, 0.95, 0.97), 0, 0.8), Vector3(0, h + 3.0 + h * 0.06, 0))
		for i in rng.randi_range(2, 5):
			var a = rng.randf() * TAU
			var pr = r * rng.randf_range(0.75, 0.9)
			var tp = Vector3(cos(a) * pr, 3.0, sin(a) * pr)
			var tree = Node3D.new()
			tree.position = tp
			tree.rotation = Vector3(rng.randf_range(-0.2, 0.2), rng.randf() * TAU, rng.randf_range(-0.2, 0.2))
			node.add_child(tree)
			PlaneBuilder.add_mesh(tree, PlaneBuilder.cylinder(0.6, 0.9, 14.0, 6), trunk, Vector3(0, 7, 0))
			for j in 5:
				var la = j * TAU / 5.0
				PlaneBuilder.add_mesh(tree, PlaneBuilder.box(Vector3(1.6, 0.3, 8.0)), leaf, Vector3(sin(la) * 3.5, 14, cos(la) * 3.5), Vector3(-0.35, la, 0))
		for i in rng.randi_range(1, 3):
			var a2 = rng.randf() * TAU
			var rp = Vector3(cos(a2), 0, sin(a2)) * r * rng.randf_range(0.95, 1.15)
			var rs = rng.randf_range(4, 10)
			PlaneBuilder.add_mesh(node, PlaneBuilder.sphere(1.0, 6), rock, rp + Vector3(0, 1, 0), Vector3(rng.randf(), rng.randf(), 0), Vector3(rs, rs * 0.6, rs))
		islands.append({"c": c, "r": r, "h": h + 3.0})


func _build_carrier() -> void:
	var node = Node3D.new()
	node.position = base_pos
	add_child(node)
	var hull = PlaneBuilder.mat(Color(0.42, 0.45, 0.5), 0.5, 0.6)
	var deck = PlaneBuilder.mat(Color(0.22, 0.23, 0.25), 0.2, 0.8)
	var white = PlaneBuilder.mat(Color(0.95, 0.95, 0.95), 0.0, 0.7)
	var red = PlaneBuilder.mat(Color(0.7, 0.15, 0.12), 0.2, 0.7)
	PlaneBuilder.add_mesh(node, PlaneBuilder.box(Vector3(46, 14, 250)), hull, Vector3(0, 6, 0))
	PlaneBuilder.add_mesh(node, PlaneBuilder.box(Vector3(46.2, 2, 250.2)), red, Vector3(0, 0, 0))
	PlaneBuilder.add_mesh(node, PlaneBuilder.box(Vector3(54, 1.2, 268)), deck, Vector3(0, 13.6, 0))
	PlaneBuilder.add_mesh(node, PlaneBuilder.box(Vector3(1.0, 0.1, 240)), white, Vector3(0, 14.25, 0))
	for i in 8:
		PlaneBuilder.add_mesh(node, PlaneBuilder.box(Vector3(14, 0.1, 1.0)), white, Vector3(0, 14.25, -110 + i * 4))
	PlaneBuilder.add_mesh(node, PlaneBuilder.box(Vector3(10, 16, 30)), hull, Vector3(20, 22, 30))
	PlaneBuilder.add_mesh(node, PlaneBuilder.box(Vector3(10.2, 2, 22)), PlaneBuilder.glass(), Vector3(20, 27, 30))
	PlaneBuilder.add_mesh(node, PlaneBuilder.cylinder(0.4, 0.4, 14, 6), hull, Vector3(20, 37, 34))
	# Самолёты на палубе — для красоты
	for i in 3:
		var parked = PlaneBuilder.build(Save.data["build"], Color(0.5, 0.6, 0.65))
		parked.position = Vector3(-12, 15.5, 60 + i * 22)
		parked.rotation.y = PI * 0.15
		node.add_child(parked)
	# Кольцо ремонта и перезарядки
	var ring_mat = StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.albedo_color = Color(0.3, 1.0, 0.45, 0.45)
	var torus = TorusMesh.new()
	torus.inner_radius = REPAIR_RADIUS - 4.0
	torus.outer_radius = REPAIR_RADIUS
	torus.rings = 64
	torus.ring_segments = 8
	repair_ring = PlaneBuilder.add_mesh(self, torus, ring_mat, repair_center)
	var beacon = OmniLight3D.new()
	beacon.light_color = Color(0.3, 1.0, 0.45)
	beacon.omni_range = 60
	beacon.light_energy = 3.0
	beacon.position = base_pos + Vector3(20, 42, 34)
	add_child(beacon)


func _build_clouds() -> void:
	var rng = RandomNumberGenerator.new()
	rng.seed = int(zone["seed"]) * 7
	var m = StandardMaterial3D.new()
	m.albedo_color = Color(1, 1, 1, 0.82) if not zone["storm"] else Color(0.5, 0.52, 0.56, 0.85)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 1.0
	var ball = PlaneBuilder.sphere(1.0, 10)
	for i in 40:
		var c = Vector3(rng.randf_range(-3000, 3000), rng.randf_range(380, 650), rng.randf_range(-3000, 3000))
		var cloud = Node3D.new()
		cloud.position = c
		add_child(cloud)
		for j in rng.randi_range(3, 6):
			var s = rng.randf_range(25, 60)
			var mi = PlaneBuilder.add_mesh(cloud, ball, m, Vector3(rng.randf_range(-60, 60), rng.randf_range(-8, 8), rng.randf_range(-40, 40)), Vector3.ZERO, Vector3(s * 1.6, s * 0.6, s))
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# --- Проверки столкновений ---------------------------------------------------

func terrain_hit(p: Vector3, margin: float = 0.0) -> bool:
	if p.y < 1.5 + margin * 0.2:
		return true
	for isl in islands:
		var d = Vector2(p.x - isl["c"].x, p.z - isl["c"].z).length()
		if d > isl["r"] * 1.05 + margin:
			continue
		var cone_r = isl["r"] * 0.8
		var top = 6.0 + (isl["h"] - 3.0) * clamp((cone_r - d) / (cone_r * 0.88), 0.0, 1.0)
		if p.y < top + margin:
			return true
	var local = p - base_pos
	if abs(local.x) < 27.0 + margin and abs(local.z) < 134.0 + margin and p.y < 16.0 + margin:
		return true
	if abs(local.x - 20.0) < 6.0 + margin and abs(local.z - 30.0) < 16.0 + margin and p.y < 44.0 + margin:
		return true
	return false


func in_repair_zone(p: Vector3) -> bool:
	return p.distance_to(repair_center) < REPAIR_RADIUS


func find_target(from: Vector3, dir: Vector3, min_dot: float, max_dist: float):
	var best = null
	var best_score = -1.0
	for e in enemies:
		if not is_instance_valid(e) or not e.alive:
			continue
		var to = e.global_position - from
		var d = to.length()
		if d > max_dist or d < 1.0:
			continue
		var dot = dir.dot(to / d)
		if dot < min_dot:
			continue
		var score = dot - d / max_dist * 0.3
		if score > best_score:
			best_score = score
			best = e
	return best


# --- Снаряды и эффекты ----------------------------------------------------------

func spawn_bullet(pos: Vector3, vel: Vector3, dmg: float, team: String, big: bool) -> void:
	var b = ProjectileScript.new()
	b.world = self
	b.vel = vel
	b.dmg = dmg
	b.team = team
	b.life = 2.2
	var mi = MeshInstance3D.new()
	mi.mesh = bullet_big_mesh if big else bullet_mesh
	mi.material_override = bullet_mat_player if team == "player" else bullet_mat_enemy
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.add_child(mi)
	add_child(b)
	b.global_position = pos


func spawn_rocket(pos: Vector3, vel: Vector3, cfg: Dictionary, team: String, target) -> void:
	var r = ProjectileScript.new()
	r.world = self
	r.vel = vel
	r.dmg = cfg["dmg"]
	r.team = team
	r.kind = "rocket"
	r.life = 6.0
	r.max_speed = cfg["speed"] + 140.0
	r.homing = cfg["homing"]
	r.target = target
	var body = PlaneBuilder.mat(Color(0.92, 0.9, 0.85), 0.2, 0.6)
	PlaneBuilder.add_mesh(r, PlaneBuilder.cylinder(0.18, 0.18, 1.9, 8), body, Vector3.ZERO, Vector3(PI / 2, 0, 0))
	PlaneBuilder.add_mesh(r, PlaneBuilder.cylinder(0.0, 0.18, 0.45, 8), PlaneBuilder.mat(Color(0.8, 0.2, 0.15)), Vector3(0, 0, -1.15), Vector3(-PI / 2, 0, 0))
	PlaneBuilder.add_mesh(r, PlaneBuilder.sphere(0.35, 8), _glow(Color(1.0, 0.7, 0.3)), Vector3(0, 0, 1.1))
	r.add_child(_smoke_trail())
	add_child(r)
	r.global_position = pos


func _smoke_trail() -> CPUParticles3D:
	var p = CPUParticles3D.new()
	p.amount = 60
	p.lifetime = 1.2
	p.local_coords = false
	var m = SphereMesh.new()
	m.radius = 0.6
	m.height = 1.2
	m.radial_segments = 6
	m.rings = 3
	var pm = StandardMaterial3D.new()
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.vertex_color_use_as_albedo = true
	pm.roughness = 1.0
	m.material = pm
	p.mesh = m
	p.position = Vector3(0, 0, 1.2)
	p.direction = Vector3(0, 0, 1)
	p.spread = 12.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 4.0
	p.gravity = Vector3(0, 1.5, 0)
	p.scale_amount_min = 1.0
	p.scale_amount_max = 2.5
	var g = Gradient.new()
	g.set_color(0, Color(1.0, 0.8, 0.5, 0.9))
	g.set_color(1, Color(0.6, 0.6, 0.62, 0.0))
	p.color_ramp = g
	return p


func explode(pos: Vector3, size: float) -> void:
	var e = ExplosionScript.new()
	add_child(e)
	e.global_position = pos
	e.setup(size)


func spark(pos: Vector3, _by_player: bool) -> void:
	var s = MeshInstance3D.new()
	s.mesh = PlaneBuilder.sphere(0.8, 6)
	s.material_override = spark_mat
	add_child(s)
	s.global_position = pos
	var tw = create_tween()
	tw.tween_property(s, "scale", Vector3.ONE * 2.5, 0.12)
	tw.tween_callback(s.queue_free)


# --- Игровой цикл ---------------------------------------------------------------

func _process(delta: float) -> void:
	_update_camera(delta)
	water.global_position = Vector3(snapped(player.global_position.x, 46.0), 0, snapped(player.global_position.z, 46.0))
	repair_ring.rotation.y += delta * 0.3
	if done:
		return
	if enemies.is_empty():
		wave_timer -= delta
		if wave_timer <= 0.0:
			if wave < zone["waves"].size():
				_spawn_wave(zone["waves"][wave])
				wave += 1
				hud.message("Волна %d из %d!" % [wave, zone["waves"].size()], 2.5)
			else:
				_victory()


func wave_text() -> String:
	if done:
		return ""
	if enemies.is_empty():
		if wave >= zone["waves"].size():
			return "Все волны отбиты!"
		return "Следующая волна через %d..." % ceil(max(0.0, wave_timer))
	return "Волна %d/%d · врагов: %d" % [wave, zone["waves"].size(), enemies.size()]


func _spawn_wave(groups: Array) -> void:
	for g in groups:
		for i in int(g[1]):
			var ang = randf() * TAU
			var dist = randf_range(900.0, 1300.0)
			var pos = player.global_position + Vector3(cos(ang) * dist, 0, sin(ang) * dist)
			var flat = Vector2(pos.x, pos.z)
			if flat.length() > MAP_RADIUS * 0.85:
				flat = flat.normalized() * MAP_RADIUS * 0.85
				pos = Vector3(flat.x, 0, flat.y)
			pos.y = clamp(player.global_position.y + randf_range(-40.0, 140.0), 160.0, 420.0)
			var e = EnemyScript.new()
			add_child(e)
			e.process_priority = -5
			e.setup(self, g[0], pos, diff_mult)
			enemies.append(e)


func on_enemy_killed(e, by_player: bool) -> void:
	enemies.erase(e)
	if done:
		return
	kills += 1
	var reward = int(e.cfg["reward"] * float(zone["reward"]))
	earned += reward
	hud.message("%s сбит! +%d монет" % [e.cfg["name"], reward] if by_player else "%s разбился! +%d" % [e.cfg["name"], reward], 1.6)
	if enemies.is_empty():
		wave_timer = 5.0


func on_player_dead() -> void:
	if done:
		return
	done = true
	var got = earned / 2
	Save.add_coins(got)
	Save.data["kills"] = int(Save.data.get("kills", 0)) + kills
	Save.save_game()
	await get_tree().create_timer(2.0).timeout
	hud.show_result("САМОЛЁТ СБИТ", "Сбито врагов: %d\nЗаработано: %d, спасено половина: %d монет.\nПрокачай самолёт в ангаре и попробуй снова!" % [kills, earned, got])


func _victory() -> void:
	done = true
	var bonus = int(150 * float(zone["reward"]))
	Save.add_coins(earned + bonus)
	Save.data["kills"] = int(Save.data.get("kills", 0)) + kills
	Save.data["wins"] = int(Save.data.get("wins", 0)) + 1
	var unlocked_text = ""
	for z in GameData.ZONES:
		if z["unlock"] == zone["id"] and not Save.data["zones"].has(z["id"]):
			Save.data["zones"][z["id"]] = true
			unlocked_text = "\nОткрыта новая зона: %s!" % z["name"]
	Save.save_game()
	hud.show_result("ПОБЕДА!", "Сбито врагов: %d\nМонеты: %d + бонус за зону %d%s" % [kills, earned, bonus, unlocked_text])


func quit_to_hangar() -> void:
	if not done:
		done = true
		Save.add_coins(earned)
		Save.data["kills"] = int(Save.data.get("kills", 0)) + kills
		Save.save_game()
	finished.emit()


func _update_camera(delta: float) -> void:
	var p = player
	var b = p.global_basis
	var offsets = [Vector3(0, 4.5, 17), Vector3(0, 9, 34)]
	var want = p.global_position + b * offsets[cam_mode]
	if not p.alive:
		want = p.global_position + Vector3(25, 15, 25)
	cam.global_position = cam.global_position.lerp(want, 1.0 - exp(-7.0 * delta))
	var look = p.global_position + p.forward() * 40.0 + b.y * 2.0
	if not p.alive:
		look = p.global_position
	var up = b.y.lerp(Vector3.UP, 0.6).normalized()
	if cam.global_position.distance_to(look) > 0.5:
		cam.look_at(look, up)
	cam.fov = lerp(cam.fov, 68.0 + clamp(p.speed - 70.0, 0.0, 80.0) * 0.12, 3.0 * delta)
