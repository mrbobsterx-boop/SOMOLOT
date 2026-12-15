class_name PlaneBuilder
extends RefCounted
## Собирает 3D-модель самолёта из деталей.
## Нос смотрит в -Z, верх — +Y, правое крыло — +X.
## Формат сборки: {fuselage, length, wings, wing_pos, engine, battery, mounts:{точка: id оружия}}


static func mat(color: Color, metal: float = 0.3, rough: float = 0.5) -> StandardMaterial3D:
	var m = StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metal
	m.roughness = rough
	return m


static func glow(color: Color, energy: float = 2.0) -> StandardMaterial3D:
	var m = StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return m


static func glass() -> StandardMaterial3D:
	var m = mat(Color(0.62, 0.85, 1.0, 0.7), 0.2, 0.05)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


static func add_mesh(parent: Node3D, mesh: Mesh, material: Material, pos: Vector3 = Vector3.ZERO, rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	parent.add_child(mi)
	return mi


static func cylinder(r_top: float, r_bottom: float, h: float, seg: int = 12) -> CylinderMesh:
	var c = CylinderMesh.new()
	c.top_radius = r_top
	c.bottom_radius = r_bottom
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c


static func sphere(r: float, seg: int = 12) -> SphereMesh:
	var s = SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = seg
	s.rings = max(4, seg / 2)
	return s


static func box(size: Vector3) -> BoxMesh:
	var b = BoxMesh.new()
	b.size = size
	return b


## Выдавливает плоский многоугольник (x, z) в толщину по Y. Для крыльев и оперения.
static func extruded(poly: PackedVector2Array, thick: float) -> ArrayMesh:
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h = thick * 0.5
	var idx = Geometry2D.triangulate_polygon(poly)
	for i in range(0, idx.size(), 3):
		for k in [0, 1, 2]:
			var p = poly[idx[i + k]]
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(p.x, h, p.y))
		for k in [2, 1, 0]:
			var p = poly[idx[i + k]]
			st.set_normal(Vector3.DOWN)
			st.add_vertex(Vector3(p.x, -h, p.y))
	var area = 0.0
	for i in poly.size():
		var a = poly[i]
		var b = poly[(i + 1) % poly.size()]
		area += a.x * b.y - b.x * a.y
	var sgn = 1.0 if area > 0.0 else -1.0
	for i in poly.size():
		var a = poly[i]
		var b = poly[(i + 1) % poly.size()]
		var d = b - a
		var n2 = Vector2(d.y, -d.x).normalized() * sgn
		var n = Vector3(n2.x, 0.0, n2.y)
		for v in [Vector3(a.x, h, a.y), Vector3(b.x, h, b.y), Vector3(b.x, -h, b.y), Vector3(a.x, h, a.y), Vector3(b.x, -h, b.y), Vector3(a.x, -h, a.y)]:
			st.set_normal(n)
			st.add_vertex(v)
	return st.commit()


static func wing_mesh(span: float, chord: float, sweep: float, thick: float = 0.18) -> ArrayMesh:
	var half = span * 0.5
	var tip = chord * 0.55
	var poly = PackedVector2Array([
		Vector2(-half, sweep - tip * 0.5), Vector2(0.0, -chord * 0.5), Vector2(half, sweep - tip * 0.5),
		Vector2(half, sweep + tip * 0.5), Vector2(0.0, chord * 0.5), Vector2(-half, sweep + tip * 0.5),
	])
	return extruded(poly, thick)


static func two_sided(m: StandardMaterial3D) -> StandardMaterial3D:
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static func propeller(blades: int, radius: float, dark: Material, red: Material) -> Node3D:
	var g = Node3D.new()
	g.name = "Prop"
	add_mesh(g, cylinder(0.0, 0.28, 0.6, 10), red, Vector3(0, 0, -0.2), Vector3(-PI / 2, 0, 0))
	for i in blades:
		var pivot = Node3D.new()
		pivot.rotation.z = float(i) / blades * TAU
		g.add_child(pivot)
		add_mesh(pivot, box(Vector3(0.24, radius, 0.06)), dark, Vector3(0, radius * 0.5, 0), Vector3(0, 0.3, 0))
	var disc_mat = StandardMaterial3D.new()
	disc_mat.albedo_color = Color(1, 1, 1, 0.0)
	disc_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	disc_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	disc_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var disc = add_mesh(g, cylinder(radius, radius, 0.02, 24), disc_mat, Vector3.ZERO, Vector3(PI / 2, 0, 0))
	disc.name = "Disc"
	return g


## Локальные координаты точки крепления на самолёте.
static func mount_position(mount: String, length: float, rad: float, span: float, wing_y: float, wing_z: float, sweep: float) -> Vector3:
	match mount:
		"nose":
			return Vector3(0, -rad * 0.75, -length * 0.42)
		"wing_l":
			return Vector3(-span * 0.36, wing_y - 0.32, wing_z + sweep * 0.7)
		"wing_r":
			return Vector3(span * 0.36, wing_y - 0.32, wing_z + sweep * 0.7)
		"top":
			return Vector3(0, rad * 0.92, length * 0.1)
		"belly":
			return Vector3(0, -rad * 1.05, length * 0.05)
		"tail":
			return Vector3(0, rad * 0.55, length * 0.36)
	return Vector3.ZERO


static func build(cfg: Dictionary, color_override = null, pilot_color = null) -> Node3D:
	var root = Node3D.new()
	root.name = "PlaneModel"
	var body = Node3D.new()
	body.name = "Body"
	root.add_child(body)

	var fus = GameData.find_part("fuselage", cfg.get("fuselage", ""))
	var wing = GameData.find_part("wings", cfg.get("wings", ""))
	var eng = GameData.find_part("engine", cfg.get("engine", ""))
	var sections = int(cfg.get("length", 0))

	var color: Color = fus["model"]["color"]
	if color_override != null:
		color = color_override
	var paint = two_sided(mat(color, 0.35, 0.5))
	var paint2 = two_sided(mat(color.darkened(0.3), 0.35, 0.55))
	var dark = mat(Color(0.17, 0.18, 0.2), 0.6, 0.4)
	var red = mat(Color(0.83, 0.25, 0.18), 0.2, 0.6)
	var green = mat(Color(0.18, 0.75, 0.44), 0.2, 0.6)
	var shape = fus["model"].get("shape", "round")

	var rad: float = fus["model"]["rad"]
	var length: float = fus["model"]["len"] * (1.0 + 0.18 * sections)

	# Корпус
	add_mesh(body, cylinder(rad * 0.35, rad, length, 12), paint, Vector3.ZERO, Vector3(PI / 2, 0, 0))
	if shape == "jet":
		add_mesh(body, cylinder(0.0, rad, length * 0.3, 12), paint, Vector3(0, 0, -length * 0.5 - length * 0.15 + 0.05), Vector3(-PI / 2, 0, 0))
		add_mesh(body, cylinder(0.0, 0.05, 1.0, 6), dark, Vector3(0, 0, -length * 0.65 - 0.4), Vector3(-PI / 2, 0, 0))
	else:
		add_mesh(body, sphere(rad, 12), paint, Vector3(0, 0, -length * 0.5), Vector3.ZERO, Vector3(1, 1, 0.8))
	if shape == "boat":
		# Днище-лодка и полоса по ватерлинии
		var keel = PrismMesh.new()
		keel.size = Vector3(rad * 2.0, rad * 0.9, length * 0.85)
		add_mesh(body, keel, paint2, Vector3(0, -rad * 0.75, -length * 0.02), Vector3(0, 0, PI))
		add_mesh(body, box(Vector3(rad * 2.05, 0.12, length * 0.8)), red, Vector3(0, -rad * 0.3, -length * 0.02))
	# Полоски секций
	for i in sections:
		add_mesh(body, cylinder(rad * 0.93, rad * 0.93, 0.15, 12), paint2, Vector3(0, 0, -length * 0.2 + i * length * 0.12), Vector3(PI / 2, 0, 0), Vector3(1.04, 1, 1.04))
	# Кабина
	add_mesh(body, sphere(rad * 0.75, 12), glass(), Vector3(0, rad * 0.55, -length * 0.12), Vector3.ZERO, Vector3(1, 0.9, 1.8))
	if pilot_color != null:
		add_mesh(body, sphere(rad * 0.3, 10), mat(pilot_color), Vector3(0, rad * 0.85, -length * 0.1))
	# Хвостовое оперение
	add_mesh(body, wing_mesh(length * 0.3, 1.3, 0.5, 0.12), paint2, Vector3(0, rad * 0.3 + length * 0.15, length * 0.42), Vector3(0, 0, PI / 2))
	add_mesh(body, wing_mesh(min(length * 0.55, 5.5), 1.1, 0.4, 0.1), paint2, Vector3(0, 0, length * 0.42))

	# Крылья
	var span: float = wing["model"]["span"]
	var chord: float = wing["model"]["chord"]
	var sweep: float = wing["model"]["sweep"]
	var wing_y = -rad * 0.35
	var wpos = cfg.get("wing_pos", "mid")
	var wing_z = -length * 0.05
	if wpos == "front":
		wing_z = -length * 0.2
	elif wpos == "back":
		wing_z = length * 0.1
	add_mesh(body, wing_mesh(span, chord, sweep), paint, Vector3(0, wing_y, wing_z))
	add_mesh(body, box(Vector3(0.3, 0.26, chord * 0.5)), red, Vector3(-span * 0.5, wing_y + 0.05, wing_z + sweep))
	add_mesh(body, box(Vector3(0.3, 0.26, chord * 0.5)), green, Vector3(span * 0.5, wing_y + 0.05, wing_z + sweep))
	if shape == "boat":
		for sx in [-1.0, 1.0]:
			add_mesh(body, cylinder(0.25, 0.25, 0.9, 6), dark, Vector3(sx * span * 0.42, wing_y - 0.45, wing_z + sweep * 0.8))
			add_mesh(body, cylinder(0.3, 0.3, 2.2, 10), paint, Vector3(sx * span * 0.42, wing_y - 0.95, wing_z + sweep * 0.8), Vector3(PI / 2, 0, 0))

	# Двигатель
	var props = []
	var flames = []
	var em = eng["model"]
	if em.get("jet", false):
		add_mesh(body, cylinder(rad * 0.55, rad * 0.7, 1.2, 12), dark, Vector3(0, 0, length * 0.5 + 0.3), Vector3(PI / 2, 0, 0))
		var flame = add_mesh(body, cylinder(rad * 0.5, 0.0, 2.2, 10), glow(Color(1.0, 0.55, 0.15), 4.0), Vector3(0, 0, length * 0.5 + 1.9), Vector3(PI / 2, 0, 0))
		flames.append(flame)
		for sx in [-1.0, 1.0]:
			add_mesh(body, box(Vector3(0.35, rad * 0.9, 1.6)), paint2, Vector3(sx * rad * 0.95, -rad * 0.1, -length * 0.05))
		if shape != "jet":
			add_mesh(body, cylinder(0.0, rad * 0.9, 1.2, 12), paint, Vector3(0, 0, -length * 0.5 - rad * 0.4), Vector3(-PI / 2, 0, 0))
	elif int(em["count"]) == 1:
		var p = propeller(int(em["blades"]), rad * 2.2, dark, red)
		var nose_z = -length * 0.5 - rad - 0.1
		if shape == "jet":
			nose_z = -length * 0.65 - 0.2
		p.position = Vector3(0, 0, nose_z)
		body.add_child(p)
		props.append(p)
	else:
		for sx in [-1.0, 1.0]:
			var x = sx * span * 0.24
			var nz = wing_z - 0.6 + sweep * 0.4
			add_mesh(body, cylinder(0.3, 0.45, 2.6, 10), paint2, Vector3(x, wing_y, nz), Vector3(PI / 2, 0, 0))
			var p2 = propeller(int(em["blades"]), 1.3, dark, red)
			p2.position = Vector3(x, wing_y, nz - 1.55)
			body.add_child(p2)
			props.append(p2)
		if shape != "jet":
			add_mesh(body, cylinder(0.0, rad * 0.9, 1.2, 12), paint, Vector3(0, 0, -length * 0.5 - rad * 0.4), Vector3(-PI / 2, 0, 0))

	# Оружие в точках крепления
	var guns = []
	var rockets = {}
	var turrets = {}
	var mount_points = {}
	var mounts = cfg.get("mounts", {})
	var rmat = mat(Color(0.91, 0.89, 0.85), 0.2, 0.6)
	for m in GameData.MOUNTS:
		var mid = m["id"]
		var mp = mount_position(mid, length, rad, span, wing_y, wing_z, sweep)
		mount_points[mid] = mp
		var id = mounts.get(mid, "")
		if id == "":
			continue
		var item = GameData.find_item(id)
		if item.is_empty() or not item.has("weapon"):
			continue
		var w = item["weapon"]
		if not (w["kind"] in m["kinds"]):
			continue
		match w["kind"]:
			"gun":
				var br = 0.14 if w["big"] else 0.08
				var barrels = 2 if id == "g_twin" else 1
				add_mesh(body, box(Vector3(0.35 * barrels, 0.3, 0.9)), dark, mp + Vector3(0, 0, 0.3))
				for b in barrels:
					var bx = 0.0 if barrels == 1 else (b - 0.5) * 0.3
					add_mesh(body, cylinder(br, br, 2.0, 8), dark, mp + Vector3(bx, 0, -0.7), Vector3(PI / 2, 0, 0))
					guns.append({"mount": mid, "muzzle": mp + Vector3(bx, 0, -1.8)})
			"rocket":
				var list = []
				var tip_mat = red if w["homing"] > 2.0 else dark
				var n = int(w["mag"])
				add_mesh(body, box(Vector3(0.25, 0.2, 1.2)), dark, mp + Vector3(0, 0.25, 0))
				for i in n:
					var col = i % 2
					var row = i / 2
					var r = Node3D.new()
					r.position = mp + Vector3((col - 0.5) * 0.38 if n > 1 else 0.0, -row * 0.36, 0)
					body.add_child(r)
					add_mesh(r, cylinder(0.16, 0.16, 1.8, 8), rmat, Vector3.ZERO, Vector3(PI / 2, 0, 0))
					add_mesh(r, cylinder(0.0, 0.16, 0.4, 8), tip_mat, Vector3(0, 0, -1.1), Vector3(-PI / 2, 0, 0))
					list.append(r)
				rockets[mid] = list
			"turret":
				var tn = Node3D.new()
				tn.name = "Turret_" + mid
				tn.position = mp
				body.add_child(tn)
				var big = id == "t_heavy"
				add_mesh(tn, sphere(0.6 if big else 0.5, 12), glass(), Vector3.ZERO, Vector3.ZERO, Vector3(1, 0.7, 1))
				add_mesh(tn, cylinder(0.08, 0.08, 1.8 if big else 1.5, 6), dark, Vector3(0, 0.2, -0.8), Vector3(PI / 2, 0, 0))
				if mid == "tail":
					tn.rotation.y = PI
				turrets[mid] = tn

	var muzzles = []
	for g in guns:
		muzzles.append(g["muzzle"])
	if muzzles.is_empty():
		muzzles.append(Vector3(0, 0, -length * 0.55))
	var first_turret = null
	for k in turrets:
		first_turret = turrets[k]
		break
	root.set_meta("info", {
		"body": body, "props": props, "flames": flames, "guns": guns, "muzzles": muzzles,
		"rockets": rockets, "turrets": turrets, "turret": first_turret, "mount_points": mount_points,
		"len": length, "rad": rad, "span": span, "water": shape == "boat",
	})
	return root


## Вращает винты и раздувает пламя реактивного двигателя. rate — обороты (рад/с).
static func spin_props(model: Node3D, rate: float, delta: float) -> void:
	var info = model.get_meta("info")
	for p in info["props"]:
		p.rotation.z += rate * delta
		var disc = p.get_node_or_null("Disc")
		if disc:
			disc.material_override.albedo_color.a = clamp(abs(rate) / 250.0, 0.0, 0.18)
	for f in info["flames"]:
		var k = clamp(rate / 55.0, 0.1, 1.2) * randf_range(0.85, 1.15)
		f.scale = Vector3(1.0, k, 1.0)


## Человечек (пилот / NPC). Руки и ноги — отдельные узлы, чтобы можно было анимировать ходьбу.
## Если в папке models/ лежит своя модель (.glb), используется она.
static func build_pilot(color: Color, model_id: String = "") -> Node3D:
	if model_id != "":
		var path = "res://models/%s.glb" % model_id
		if ResourceLoader.exists(path):
			var scene = load(path)
			if scene is PackedScene:
				var holder = Node3D.new()
				var inst = scene.instantiate()
				inst.rotation.y = PI
				holder.add_child(inst)
				holder.set_meta("custom", inst)
				return holder
	var g = Node3D.new()
	var suit = mat(color, 0.1, 0.8)
	var skin = mat(Color(0.96, 0.8, 0.67), 0.0, 0.8)
	var dark = mat(Color(0.15, 0.15, 0.18), 0.1, 0.7)
	var limbs = {}
	for side in [-1.0, 1.0]:
		var hip = Node3D.new()
		hip.position = Vector3(side * 0.17, 0.92, 0)
		g.add_child(hip)
		add_mesh(hip, cylinder(0.14, 0.16, 0.9, 8), dark, Vector3(0, -0.45, 0))
		add_mesh(hip, box(Vector3(0.24, 0.12, 0.36)), dark, Vector3(0, -0.88, -0.06))
		limbs["leg_l" if side < 0 else "leg_r"] = hip
		var shoulder = Node3D.new()
		shoulder.position = Vector3(side * 0.42, 1.68, 0)
		g.add_child(shoulder)
		add_mesh(shoulder, cylinder(0.1, 0.1, 0.8, 8), suit, Vector3(0, -0.4, 0))
		add_mesh(shoulder, sphere(0.1, 8), skin, Vector3(0, -0.82, 0))
		limbs["arm_l" if side < 0 else "arm_r"] = shoulder
	var torso = CapsuleMesh.new()
	torso.radius = 0.32
	torso.height = 1.1
	add_mesh(g, torso, suit, Vector3(0, 1.3, 0))
	var head = Node3D.new()
	head.position = Vector3(0, 2.05, 0)
	g.add_child(head)
	add_mesh(head, sphere(0.26, 12), skin)
	add_mesh(head, sphere(0.29, 12), suit, Vector3(0, 0.07, 0.03), Vector3.ZERO, Vector3(1, 0.7, 1))
	add_mesh(head, box(Vector3(0.36, 0.1, 0.05)), glass(), Vector3(0, 0.05, -0.25))
	add_mesh(head, box(Vector3(0.05, 0.05, 0.05)), dark, Vector3(-0.09, -0.02, -0.25))
	add_mesh(head, box(Vector3(0.05, 0.05, 0.05)), dark, Vector3(0.09, -0.02, -0.25))
	limbs["head"] = head
	g.set_meta("limbs", limbs)
	return g


## Анимация ходьбы / покоя для человечка из build_pilot. phase растёт со временем,
## amount 0..1 — насколько сильно шагает.
static func animate_pilot(figure: Node3D, phase: float, amount: float, talking: bool = false) -> void:
	if figure.has_meta("custom"):
		var inst = figure.get_meta("custom")
		var ap = inst.find_child("AnimationPlayer", true, false)
		if ap:
			var want = "walk" if amount > 0.2 else "idle"
			for name in ap.get_animation_list():
				if name.to_lower().contains(want) and ap.current_animation != name:
					ap.play(name)
					break
		return
	if not figure.has_meta("limbs"):
		return
	var l = figure.get_meta("limbs")
	var sw = sin(phase) * 0.7 * amount
	l["leg_l"].rotation.x = sw
	l["leg_r"].rotation.x = -sw
	l["arm_l"].rotation.x = -sw * 0.8
	l["arm_r"].rotation.x = sw * 0.8
	var idle = sin(phase * 0.3) * 0.04 * (1.0 - amount)
	l["head"].rotation.x = idle + (sin(phase * 2.5) * 0.08 if talking else 0.0)
	l["arm_r"].rotation.z = (sin(phase * 1.7) * 0.25 + 0.2) if talking else 0.0
