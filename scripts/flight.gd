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
var cam_yaw = 0.0
var cam_pitch = 0.04
var cam_dist = 18.0
## Куда смотрит прицел (далеко и близко) и захваченная цель
var aim_point = Vector3.ZERO
var aim_point_near = Vector3.ZERO
var locked = null
var lock_t = 0.0
var goal_done = false
var hud
var water: MeshInstance3D
var enemies = []
var islands = []
var base_pos = Vector3.ZERO
var repair_center = Vector3(0, 75, 0)
var repair_ring: MeshInstance3D

var allies = []
var spawn_t = 2.0
var ally_t = 8.0
var earned = 0
var kills = 0
var done = false
var diff_mult = 1.0
var extra_enemies = 0
## Кинокамера «суперудара»
var killcam_t = 0.0
var killcam_target = null
var killcam_angle = 0.0
var killcam_cd = 0.0
var last_kill_time = -100.0

var bullet_mesh: BoxMesh
var bullet_big_mesh: BoxMesh
var bullet_mat_player: StandardMaterial3D
var bullet_mat_enemy: StandardMaterial3D
var spark_mat: StandardMaterial3D


func _ready() -> void:
	zone = Save.zone()
	stats = Save.compute_stats()
	# Сложность: зона + сила твоего самолёта (прокачался — враги злее)
	var power = float(stats.get("power", 1.0))
	diff_mult = (1.0 + (int(zone["diff"]) - 1) * 0.25) * clamp(0.9 + (power - 1.0) * 0.45, 0.9, 2.4)
	extra_enemies = int(clamp((power - 1.2) * 2.0, 0.0, 3.0))
	_make_shared_resources()
	_build_environment()
	_build_water()
	_build_islands()
	_build_carrier()
	_build_clouds()

	player = PlayerScript.new()
	add_child(player)
	player.process_priority = -10
	player.position = Vector3(0, 110, 240)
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
	hud.message("Зона: %s. Наводи мышкой на врага и стреляй!" % zone["name"], 4.0)
	process_priority = 10
	aim_point = player.global_position + Vector3.FORWARD * 800.0
	aim_point_near = player.global_position + Vector3.FORWARD * 400.0
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	for i in int(zone["allies"]):
		_spawn_ally(true)
	Sfx.music("music_flight")


func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Engine.time_scale = 1.0
	Sfx.engine("")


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


## Список целей для команды: союзники и игрок бьют врагов, враги — игрока и союзников.
func targets_for(team: String) -> Array:
	if team == "enemy":
		var list = allies.duplicate()
		list.append(player)
		return list
	return enemies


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


## Дым и огонь за подбитым самолётом.
func make_smoke(big: bool) -> CPUParticles3D:
	var p = CPUParticles3D.new()
	p.amount = 90 if big else 60
	p.lifetime = 2.2
	p.local_coords = false
	var m = SphereMesh.new()
	m.radius = 1.0
	m.height = 2.0
	m.radial_segments = 6
	m.rings = 3
	var pm = StandardMaterial3D.new()
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.vertex_color_use_as_albedo = true
	pm.roughness = 1.0
	m.material = pm
	p.mesh = m
	p.direction = Vector3(0, 1, 0)
	p.spread = 30.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 6.0
	p.gravity = Vector3(0, 3, 0)
	p.scale_amount_min = 1.2
	p.scale_amount_max = 3.5
	var g = Gradient.new()
	g.set_color(0, Color(1.0, 0.55, 0.15, 1.0))
	g.set_color(1, Color(0.08, 0.08, 0.08, 0.0))
	g.add_point(0.15, Color(0.25, 0.22, 0.2, 0.9))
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

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var sens = 0.0025 * float(Save.data.get("mouse_sens", 1.0))
		cam_yaw -= event.relative.x * sens
		cam_pitch = clamp(cam_pitch - event.relative.y * sens, -1.35, 1.35)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			cam_dist = max(10.0, cam_dist - 2.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			cam_dist = min(45.0, cam_dist + 2.0)
		elif Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not get_tree().paused and not done:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _process(delta: float) -> void:
	var real_delta = delta / max(Engine.time_scale, 0.01)
	killcam_cd -= real_delta
	if killcam_t > 0.0:
		killcam_t -= real_delta
		if killcam_t <= 0.0 or done:
			killcam_t = 0.0
			Engine.time_scale = 1.0
	# Прицел: правый стик геймпада и A/D тоже крутят камеру
	var look = Vector2(Input.get_axis("look_left", "look_right"), Input.get_axis("look_up", "look_down"))
	var turn = Input.get_axis("turn_left", "turn_right")
	cam_yaw -= (look.x * 2.2 + turn * 1.1) * delta
	cam_pitch = clamp(cam_pitch - look.y * 1.6 * delta, -1.35, 1.35)
	_update_camera(delta)
	_update_lock(delta)
	water.global_position = Vector3(snapped(player.global_position.x, 46.0), 0, snapped(player.global_position.z, 46.0))
	repair_ring.rotation.y += delta * 0.3
	if done:
		return
	# Враги появляются случайно, пока их меньше лимита зоны
	spawn_t -= delta
	if spawn_t <= 0.0 and enemies.size() < int(zone["max_enemies"]) + extra_enemies:
		_spawn_enemy()
		spawn_t = randf_range(2.0, 6.0) if enemies.size() > 1 else 1.0
	ally_t -= delta
	if ally_t <= 0.0:
		ally_t = 12.0
		if allies.size() < int(zone["allies"]):
			_spawn_ally(false)


func status_text() -> String:
	var goal = int(zone["goal"])
	var t = "Врагов в небе: %d · Союзников: %d" % [enemies.size(), allies.size()]
	if goal > 0 and not goal_done:
		t += "\nСбей %d из %d, чтобы открыть новую зону" % [min(kills, goal), goal]
	return t


func _pick_enemy_type() -> String:
	var weights: Dictionary = zone["spawn"]
	var total = 0.0
	for k in weights:
		total += weights[k]
	var r = randf() * total
	for k in weights:
		r -= weights[k]
		if r <= 0.0:
			return k
	return weights.keys()[0]


func _spawn_enemy() -> void:
	var ang = randf() * TAU
	var dist = randf_range(900.0, 1400.0)
	var pos = player.global_position + Vector3(cos(ang) * dist, 0, sin(ang) * dist)
	var flat = Vector2(pos.x, pos.z)
	if flat.length() > MAP_RADIUS * 0.85:
		flat = flat.normalized() * MAP_RADIUS * 0.85
		pos = Vector3(flat.x, 0, flat.y)
	pos.y = clamp(player.global_position.y + randf_range(-40.0, 140.0), 160.0, 420.0)
	var e = EnemyScript.new()
	add_child(e)
	e.process_priority = -5
	e.setup(self, _pick_enemy_type(), pos, diff_mult, "enemy")
	enemies.append(e)


func _spawn_ally(at_start: bool) -> void:
	var ang = randf() * TAU
	var pos = base_pos + Vector3(cos(ang) * 250.0, randf_range(140.0, 220.0), sin(ang) * 250.0)
	if at_start:
		pos = player.global_position + Vector3(randf_range(-80, 80), randf_range(20, 60), randf_range(40, 120))
	var a = EnemyScript.new()
	add_child(a)
	a.process_priority = -5
	a.setup(self, "ally", pos, 1.0, "ally")
	allies.append(a)


func on_bot_killed(bot, by_team: String, kind: String = "bullet") -> void:
	if bot.team == "ally":
		allies.erase(bot)
		if not done:
			hud.message("Союзник сбит!", 1.5)
		return
	enemies.erase(bot)
	if locked == bot:
		locked = null
	if done or by_team != "player":
		return
	kills += 1
	var reward = int(bot.cfg["reward"] * float(zone["reward"]))
	# Суперудар: ракетой, издалека, двойное сбитие или сбит ас/штурмовик
	var now = Time.get_ticks_msec() / 1000.0
	var dist = bot.global_position.distance_to(player.global_position)
	var reason = ""
	if kind == "rocket":
		reason = "РАКЕТОЙ"
	elif dist > 450.0:
		reason = "ИЗДАЛЕКА (%d м)" % dist
	elif now - last_kill_time < 4.0:
		reason = "ДВОЙНОЕ СБИТИЕ"
	elif bot.type_id in ["ace", "gunship"]:
		reason = "ГРОЗНЫЙ ВРАГ"
	last_kill_time = now
	if reason != "" and killcam_cd <= 0.0:
		var bonus = int(reward * 0.5)
		earned += reward + bonus
		hud.message("СУПЕРУДАР %s! +%d (+%d бонус)" % [reason, reward, bonus], 2.5)
		_start_killcam(bot)
	else:
		earned += reward
		hud.message("%s сбит! +%d монет" % [bot.cfg["name"], reward], 1.6)
	var goal = int(zone["goal"])
	if goal > 0 and kills >= goal and not goal_done:
		goal_done = true
		var zbonus = int(500 * float(zone["reward"]))
		earned += zbonus
		for z in GameData.ZONES:
			if z["unlock"] == zone["id"] and not Save.data["zones"].has(z["id"]):
				Save.data["zones"][z["id"]] = true
				Save.save_game()
				hud.message("Открыта новая зона: %s! Бонус +%d" % [z["name"], zbonus], 4.0)


## Замедление времени и красивая камера вокруг сбитого врага.
func _start_killcam(bot) -> void:
	killcam_t = 2.0
	killcam_cd = 9.0
	killcam_target = bot
	killcam_angle = randf() * TAU
	Engine.time_scale = 0.3
	Sfx.play("slowmo", 1.0)


func on_player_hit_down() -> void:
	locked = null


## Захват цели: враг ближе всего к центру прицела.
func _update_lock(delta: float) -> void:
	var cam_fwd = -cam.global_basis.z
	var best = null
	var best_ang = 0.1
	if locked != null and is_instance_valid(locked) and locked.alive:
		var la = cam_fwd.angle_to(locked.global_position - cam.global_position)
		if la < 0.16 and locked.global_position.distance_to(player.global_position) < 1600.0:
			best = locked
			best_ang = la * 0.6
	for e in enemies:
		if not is_instance_valid(e) or not e.alive:
			continue
		var d = e.global_position.distance_to(player.global_position)
		if d > 1500.0:
			continue
		var a = cam_fwd.angle_to(e.global_position - cam.global_position)
		if a < best_ang:
			best_ang = a
			best = e
	if best != locked:
		lock_t = 0.0
		if best != null:
			Sfx.play("lock", 0.6)
	locked = best
	if locked != null:
		lock_t += delta


func on_player_dead() -> void:
	if done:
		return
	done = true
	Engine.time_scale = 1.0
	killcam_t = 0.0
	var got = int(earned * 0.75)
	Save.add_coins(got)
	Save.data["kills"] = int(Save.data.get("kills", 0)) + kills
	Save.save_game()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await get_tree().create_timer(2.0).timeout
	hud.show_result("САМОЛЁТ СБИТ", "Сбито врагов: %d\nЗаработано: %d, сохранено 75%%: %d монет.\nПрокачай самолёт в ангаре и лети снова!" % [kills, earned, got])


func quit_to_hangar() -> void:
	if not done:
		done = true
		Save.add_coins(earned)
		Save.data["kills"] = int(Save.data.get("kills", 0)) + kills
		Save.save_game()
	finished.emit()


func _update_camera(delta: float) -> void:
	var p = player
	if killcam_t > 0.0 and killcam_target != null and is_instance_valid(killcam_target):
		var real_delta = delta / max(Engine.time_scale, 0.01)
		killcam_angle += real_delta * 0.9
		var tp = killcam_target.global_position
		var off = Vector3(cos(killcam_angle) * 26.0, 9.0, sin(killcam_angle) * 26.0)
		cam.global_position = cam.global_position.lerp(tp + off, 1.0 - exp(-10.0 * real_delta))
		cam.look_at(tp, Vector3.UP)
		cam.fov = lerp(cam.fov, 55.0, 4.0 * real_delta)
		return
	if p.falling:
		var fwant = p.global_position - p.forward() * 22.0 + Vector3.UP * 8.0
		cam.global_position = cam.global_position.lerp(fwant, 1.0 - exp(-6.0 * delta))
		cam.look_at(p.global_position, Vector3.UP)
		return
	var aim_basis = Basis.from_euler(Vector3(cam_pitch, cam_yaw, 0.0))
	var aim_dir = aim_basis * Vector3.FORWARD
	var dist = cam_dist * (1.0 + cam_mode)
	var want = p.global_position - aim_dir * dist + aim_basis.y * dist * 0.22
	if not p.alive:
		want = p.global_position + Vector3(25, 15, 25)
	cam.global_position = cam.global_position.lerp(want, 1.0 - exp(-12.0 * delta))
	if not p.alive:
		cam.look_at(p.global_position, Vector3.UP)
		return
	cam.global_basis = aim_basis
	var cam_fwd = -cam.global_basis.z
	aim_point = cam.global_position + cam_fwd * (800.0 + dist)
	aim_point_near = cam.global_position + cam_fwd * (350.0 + dist)
	cam.fov = lerp(cam.fov, 70.0 + clamp(p.speed - 70.0, 0.0, 80.0) * 0.1, 3.0 * delta)
