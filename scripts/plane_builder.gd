class_name PlaneBuilder
extends RefCounted
## Собирает 3D-модель самолёта из деталей (корпус, крылья, винты, оружие).
## Самолёт смотрит носом в -Z, верх — +Y, правое крыло — +X.
## Всё строится кодом, без готовых моделей, поэтому любую деталь легко поменять.


static func mat(color: Color, metal: float = 0.3, rough: float = 0.5) -> StandardMaterial3D:
	var m = StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metal
	m.roughness = rough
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


## Выдавливает плоский многоугольник (x, z) в толщину по Y. Нужен для крыльев и оперения.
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
	# Направление обхода, чтобы нормали боковых граней смотрели наружу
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
		Vector2(-half, sweep - tip * 0.5),
		Vector2(0.0, -chord * 0.5),
		Vector2(half, sweep - tip * 0.5),
		Vector2(half, sweep + tip * 0.5),
		Vector2(0.0, chord * 0.5),
		Vector2(-half, sweep + tip * 0.5),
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
	# Полупрозрачный диск — заметен, когда винт быстро крутится
	var disc_mat = StandardMaterial3D.new()
	disc_mat.albedo_color = Color(1, 1, 1, 0.0)
	disc_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	disc_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	disc_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var disc = add_mesh(g, cylinder(radius, radius, 0.02, 24), disc_mat, Vector3.ZERO, Vector3(PI / 2, 0, 0))
	disc.name = "Disc"
	return g


## build — словарь slot -> id детали. Возвращает Node3D, у которого в meta("info")
## лежат ссылки на винты, стволы, ракеты и турель.
static func build(cfg: Dictionary, color_override = null, pilot_color = null) -> Node3D:
	var root = Node3D.new()
	root.name = "PlaneModel"
	var body = Node3D.new()
	body.name = "Body"
	root.add_child(body)

	var fus = GameData.find_part("fuselage", cfg.get("fuselage", ""))
	var wing = GameData.find_part("wings", cfg.get("wings", ""))
	var prop = GameData.find_part("prop", cfg.get("prop", ""))
	var gun = GameData.find_part("gun", cfg.get("gun", ""))
	var rockets = GameData.find_part("rockets", cfg.get("rockets", ""))
	var turret = GameData.find_part("turret", cfg.get("turret", ""))

	var color: Color = fus["model"]["color"]
	if color_override != null:
		color = color_override
	var paint = two_sided(mat(color, 0.35, 0.5))
	var paint2 = two_sided(mat(color.darkened(0.3), 0.35, 0.55))
	var dark = mat(Color(0.17, 0.18, 0.2), 0.6, 0.4)
	var red = mat(Color(0.83, 0.25, 0.18), 0.2, 0.6)
	var green = mat(Color(0.18, 0.75, 0.44), 0.2, 0.6)

	var length: float = fus["model"]["len"]
	var rad: float = fus["model"]["rad"]

	# Фюзеляж: нос (-Z) толще, хвост (+Z) сужается
	add_mesh(body, cylinder(rad * 0.35, rad, length, 12), paint, Vector3.ZERO, Vector3(PI / 2, 0, 0))
	add_mesh(body, sphere(rad, 12), paint, Vector3(0, 0, -length * 0.5), Vector3.ZERO, Vector3(1, 1, 0.8))
	# Кабина
	add_mesh(body, sphere(rad * 0.75, 12), glass(), Vector3(0, rad * 0.55, -length * 0.12), Vector3.ZERO, Vector3(1, 0.9, 1.8))
	if pilot_color != null:
		add_mesh(body, sphere(rad * 0.3, 10), mat(pilot_color), Vector3(0, rad * 0.85, -length * 0.1))
	# Хвостовое оперение
	add_mesh(body, wing_mesh(length * 0.34, 1.3, 0.5, 0.12), paint2, Vector3(0, rad * 0.3 + length * 0.17, length * 0.42), Vector3(0, 0, PI / 2))
	add_mesh(body, wing_mesh(length * 0.55, 1.1, 0.4, 0.1), paint2, Vector3(0, 0, length * 0.42))

	# Крылья
	var span: float = wing["model"]["span"]
	var chord: float = wing["model"]["chord"]
	var sweep: float = wing["model"]["sweep"]
	var wing_y = -rad * 0.35
	var wing_z = -length * 0.05
	add_mesh(body, wing_mesh(span, chord, sweep), paint, Vector3(0, wing_y, wing_z))
	add_mesh(body, box(Vector3(0.3, 0.26, chord * 0.5)), red, Vector3(-span * 0.5, wing_y + 0.05, wing_z + sweep))
	add_mesh(body, box(Vector3(0.3, 0.26, chord * 0.5)), green, Vector3(span * 0.5, wing_y + 0.05, wing_z + sweep))

	# Винты
	var props = []
	if int(prop["model"]["count"]) == 1:
		var p = propeller(int(prop["model"]["blades"]), rad * 2.2, dark, red)
		p.position = Vector3(0, 0, -length * 0.5 - rad - 0.1)
		body.add_child(p)
		props.append(p)
	else:
		for sx in [-1.0, 1.0]:
			var x = sx * span * 0.26
			var nz = wing_z - 0.6 + sweep * 0.5
			add_mesh(body, cylinder(0.3, 0.45, 2.6, 10), paint2, Vector3(x, wing_y, nz), Vector3(PI / 2, 0, 0))
			var p2 = propeller(int(prop["model"]["blades"]), 1.3, dark, red)
			p2.position = Vector3(x, wing_y, nz - 1.55)
			body.add_child(p2)
			props.append(p2)
		add_mesh(body, cylinder(0.0, rad * 0.9, 1.2, 12), paint, Vector3(0, 0, -length * 0.5 - rad * 0.4), Vector3(-PI / 2, 0, 0))

	# Стволы пушки
	var muzzles = []
	var gw = gun["weapon"]
	var barrels = int(gw["barrels"])
	var br = 0.14 if gw["big"] else 0.08
	for i in barrels:
		var x = 0.0
		var y = -rad * 0.75
		if barrels > 1:
			x = (-1.0 if i == 0 else 1.0) * rad * 1.3
			y = -rad * 0.4
		add_mesh(body, cylinder(br, br, 2.2, 8), dark, Vector3(x, y, -length * 0.45), Vector3(PI / 2, 0, 0))
		muzzles.append(Vector3(x, y, -length * 0.45 - 1.2))

	# Ракеты под крыльями
	var rocket_nodes = []
	var rw = rockets.get("weapon")
	if rw != null:
		var rmat = mat(Color(0.91, 0.89, 0.85), 0.2, 0.6)
		var tip_mat = red if rw["homing"] > 0.0 else dark
		for i in int(rw["mag"]):
			var side = -1.0 if i % 2 == 0 else 1.0
			var k = i / 2
			var r = Node3D.new()
			r.position = Vector3(side * (span * 0.18 + k * 0.6), wing_y - 0.38, wing_z + sweep * 0.3)
			body.add_child(r)
			add_mesh(r, cylinder(0.16, 0.16, 1.8, 8), rmat, Vector3.ZERO, Vector3(PI / 2, 0, 0))
			add_mesh(r, cylinder(0.0, 0.16, 0.4, 8), tip_mat, Vector3(0, 0, -1.1), Vector3(-PI / 2, 0, 0))
			rocket_nodes.append(r)

	# Турель
	var turret_node = null
	var tw = turret.get("weapon")
	if tw != null:
		turret_node = Node3D.new()
		turret_node.name = "Turret"
		turret_node.position = Vector3(0, rad * 0.85, length * 0.05 if tw["full"] else length * 0.25)
		body.add_child(turret_node)
		var dome_mat = glass()
		add_mesh(turret_node, sphere(0.5, 12), dome_mat, Vector3.ZERO, Vector3.ZERO, Vector3(1, 0.7, 1))
		add_mesh(turret_node, cylinder(0.07, 0.07, 1.6, 6), dark, Vector3(0, 0.2, -0.8), Vector3(PI / 2, 0, 0))
		if not tw["full"]:
			turret_node.rotation.y = PI

	root.set_meta("info", {
		"body": body, "props": props, "muzzles": muzzles, "rockets": rocket_nodes,
		"turret": turret_node, "len": length, "rad": rad, "span": span,
	})
	return root


## Вращает винты. rate — радиан в секунду.
static func spin_props(model: Node3D, rate: float, delta: float) -> void:
	var info = model.get_meta("info")
	for p in info["props"]:
		p.rotation.z += rate * delta
		var disc = p.get_node_or_null("Disc")
		if disc:
			disc.material_override.albedo_color.a = clamp(abs(rate) / 250.0, 0.0, 0.18)


## Фигурка пилота для ангара.
static func build_pilot(color: Color) -> Node3D:
	var g = Node3D.new()
	var suit = mat(color, 0.1, 0.8)
	var skin = mat(Color(0.96, 0.8, 0.67), 0.0, 0.8)
	var dark = mat(Color(0.15, 0.15, 0.18), 0.1, 0.7)
	add_mesh(g, cylinder(0.14, 0.16, 0.9, 8), dark, Vector3(-0.17, 0.45, 0))
	add_mesh(g, cylinder(0.14, 0.16, 0.9, 8), dark, Vector3(0.17, 0.45, 0))
	var torso = CapsuleMesh.new()
	torso.radius = 0.32
	torso.height = 1.1
	add_mesh(g, torso, suit, Vector3(0, 1.3, 0))
	add_mesh(g, cylinder(0.1, 0.1, 0.8, 8), suit, Vector3(-0.42, 1.3, 0), Vector3(0, 0, 0.25))
	add_mesh(g, cylinder(0.1, 0.1, 0.8, 8), suit, Vector3(0.42, 1.3, 0), Vector3(0, 0, -0.25))
	add_mesh(g, sphere(0.26, 12), skin, Vector3(0, 2.05, 0))
	add_mesh(g, sphere(0.29, 12), suit, Vector3(0, 2.12, 0.03), Vector3.ZERO, Vector3(1, 0.7, 1))
	add_mesh(g, box(Vector3(0.36, 0.1, 0.05)), glass(), Vector3(0, 2.1, -0.25))
	return g
