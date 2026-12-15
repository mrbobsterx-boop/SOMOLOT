extends Node3D
## Ангар, по которому можно ходить.
## E (или ПКМ) — взаимодействие: верстак → конструктор, ноутбук → КрутоМаркет,
## доска на стене → карта и вылет, самолёт → вылет, NPC → разговор,
## картина на стене → комната Жени.

signal launch_requested

const WalkerScript = preload("res://scripts/walker.gd")
const NpcScript = preload("res://scripts/npc.gd")
const DialogScript = preload("res://scripts/dialog_ui.gd")
const ShopScript = preload("res://scripts/shop_ui.gd")
const BuilderScript = preload("res://scripts/builder_ui.gd")

const ROOM = Vector3(1000, 0, 0)

var walker
var orbit_cam: Camera3D
var orbit_yaw = 0.7
var orbit_pitch = 0.3
var orbit_dist = 22.0
var orbit_drag = false
var platform: Node3D
var plane_node: Node3D
var marker: MeshInstance3D
var jenya: Node3D
var jenya_figure: Node3D

var mode = "walk"
var interactables = []
var current = null
var npcs = []

var ui_root: Control
var coins_label: Label
var prompt_label: Label
var hint_label: Label
var map_panel: PanelContainer
var map_area: Panel
var zone_info: Label
var pause_panel: PanelContainer
var builder
var shop
var dialog
var fade: ColorRect
var in_room = false


func _ready() -> void:
	_build_world()
	_build_room()
	_build_ui()
	walker = WalkerScript.new()
	add_child(walker)
	walker.global_position = Vector3(0, 0.1, 17)
	walker.cam_yaw = 0.0
	walker.cam.current = true
	_spawn_npcs()
	_rebuild_plane()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Sfx.music("music_hangar")
	Sfx.engine("")
	# Для отладки/скриншотов: --open=builder|shop|map|room|talk
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--open="):
			_debug_open(a.substr(7))


func _debug_open(what: String) -> void:
	await get_tree().process_frame
	match what:
		"builder":
			open_builder()

		"shop":
			open_shop()
		"map":
			open_map()
		"room":
			_enter_room()
		"talk":
			walker.global_position = npcs[1].global_position + Vector3(0, 0, 3)
			walker.cam_yaw = 0.0
			await get_tree().create_timer(0.5).timeout
			talk_to(npcs[1])
		"walk":
			walker.global_position = Vector3(-8, 0.1, 18)
			walker.cam_yaw = -0.5


# --- Мир -----------------------------------------------------------------------

func _collider(pos: Vector3, size: Vector3) -> void:
	var b = StaticBody3D.new()
	var cs = CollisionShape3D.new()
	var sh = BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	b.add_child(cs)
	b.position = pos
	add_child(b)


func _solid(mesh_size: Vector3, material: Material, pos: Vector3) -> MeshInstance3D:
	var mi = PlaneBuilder.add_mesh(self, PlaneBuilder.box(mesh_size), material, pos)
	_collider(pos, mesh_size)
	return mi


func _emissive(c: Color, e: float = 2.0) -> StandardMaterial3D:
	return PlaneBuilder.glow(c, e)


func _label3d(text: String, pos: Vector3, size: int = 64, color: Color = Color.WHITE, billboard: bool = false) -> Label3D:
	var l = Label3D.new()
	l.text = text
	l.position = pos
	l.font_size = size
	l.outline_size = 8
	l.modulate = color
	l.pixel_size = 0.006
	if billboard:
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(l)
	return l


func _build_world() -> void:
	var env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.05, 0.06, 0.08)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.6, 0.7)
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	var we = WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var concrete = PlaneBuilder.mat(Color(0.36, 0.37, 0.39), 0.0, 0.85)
	var wall = PlaneBuilder.mat(Color(0.25, 0.28, 0.32), 0.3, 0.7)
	var yellow = PlaneBuilder.mat(Color("f2c14e"), 0.0, 0.6)
	var steel = PlaneBuilder.mat(Color(0.5, 0.52, 0.56), 0.8, 0.35)
	var wood = PlaneBuilder.mat(Color(0.55, 0.38, 0.22), 0.0, 0.8)
	var red = PlaneBuilder.mat(Color(0.75, 0.2, 0.15), 0.2, 0.6)
	var dark = PlaneBuilder.mat(Color(0.15, 0.16, 0.18), 0.4, 0.6)

	_solid(Vector3(70, 0.2, 60), concrete, Vector3(0, -0.1, 0))
	_solid(Vector3(70, 22, 0.5), wall, Vector3(0, 11, 25))
	_solid(Vector3(0.5, 22, 60), wall, Vector3(-35, 11, 0))
	_solid(Vector3(0.5, 22, 60), wall, Vector3(35, 11, 0))
	PlaneBuilder.add_mesh(self, PlaneBuilder.box(Vector3(70, 0.5, 60)), wall, Vector3(0, 22, 0))
	for i in range(-3, 4):
		PlaneBuilder.add_mesh(self, PlaneBuilder.box(Vector3(70, 0.6, 0.6)), steel, Vector3(0, 20.5, i * 8))
	# Ворота с видом на океан и невидимая преграда
	var sky_mat = StandardMaterial3D.new()
	sky_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sky_mat.albedo_color = Color(0.45, 0.72, 0.95)
	PlaneBuilder.add_mesh(self, PlaneBuilder.box(Vector3(44, 9, 0.2)), sky_mat, Vector3(0, 13.5, -30))
	var sea_mat = StandardMaterial3D.new()
	sea_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sea_mat.albedo_color = Color(0.1, 0.38, 0.6)
	PlaneBuilder.add_mesh(self, PlaneBuilder.box(Vector3(44, 9, 0.2)), sea_mat, Vector3(0, 4.5, -30))
	_solid(Vector3(13, 22, 0.5), wall, Vector3(-28.5, 11, -30))
	_solid(Vector3(13, 22, 0.5), wall, Vector3(28.5, 11, -30))
	PlaneBuilder.add_mesh(self, PlaneBuilder.box(Vector3(44, 4, 0.5)), wall, Vector3(0, 20, -30))
	_collider(Vector3(0, 5, -28), Vector3(44, 10, 0.5))
	for x in [-9.0, 9.0]:
		PlaneBuilder.add_mesh(self, PlaneBuilder.box(Vector3(0.4, 0.02, 50)), yellow, Vector3(x, 0.01, -4))

	# Свет
	var sun = DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.5, 0)
	sun.light_energy = 0.4
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 80.0
	add_child(sun)
	for p in [Vector3(-14, 16, 2), Vector3(0, 16, 2), Vector3(14, 16, 2), Vector3(-14, 14, 16), Vector3(14, 14, 16)]:
		var l = OmniLight3D.new()
		l.position = p
		l.omni_range = 30
		l.light_energy = 1.4
		l.light_color = Color(1.0, 0.93, 0.82)
		l.shadow_enabled = p.x == 0.0
		add_child(l)
		PlaneBuilder.add_mesh(self, PlaneBuilder.box(Vector3(3, 0.3, 1)), _emissive(Color(1, 0.95, 0.85)), Vector3(p.x, 19.8, p.z))

	# Платформа с самолётом
	PlaneBuilder.add_mesh(self, PlaneBuilder.cylinder(9, 9.5, 0.15, 48), steel, Vector3(0, 0.07, 0))
	PlaneBuilder.add_mesh(self, PlaneBuilder.cylinder(9.6, 9.6, 0.05, 48), _emissive(Color("f2c14e")), Vector3(0, 0.02, 0))
	platform = Node3D.new()
	platform.position = Vector3(0, 0.15, 0)
	add_child(platform)
	_collider(Vector3(0, 2, 0), Vector3(5, 4, 9))
	interactables.append({"pos": Vector3(0, 0, 0), "r": 8.5, "text": "Сесть в самолёт и вылететь", "cb": _launch})

	# Верстак
	var wb = Vector3(-13, 0, 9)
	_solid(Vector3(5, 1.1, 2), wood, wb + Vector3(0, 0.55, 0))
	PlaneBuilder.add_mesh(self, PlaneBuilder.box(Vector3(5.2, 0.15, 2.2)), steel, wb + Vector3(0, 1.15, 0))
	PlaneBuilder.add_mesh(self, PlaneBuilder.box(Vector3(5, 2.5, 0.15)), PlaneBuilder.mat(Color(0.3, 0.32, 0.36)), wb + Vector3(0, 2.4, 1.0))
	for i in 6:
		PlaneBuilder.add_mesh(self, PlaneBuilder.box(Vector3(0.12, 0.7, 0.08)), dark, wb + Vector3(-2 + i * 0.8, 2.6, 0.9))
	PlaneBuilder.add_mesh(self, PlaneBuilder.box(Vector3(0.8, 0.5, 0.6)), red, wb + Vector3(-1.6, 1.45, 0))
	PlaneBuilder.add_mesh(self, PlaneBuilder.cylinder(0.3, 0.3, 0.6, 12), steel, wb + Vector3(1.2, 1.5, -0.2), Vector3(0, 0, PI / 2))
	PlaneBuilder.add_mesh(self, PlaneBuilder.box(Vector3(1.0, 0.1, 0.6)), steel, wb + Vector3(0.2, 1.25, 0.2))
	_label3d("ВЕРСТАК", wb + Vector3(0, 3.9, 0.9), 80, UI.ACCENT, true)
	interactables.append({"pos": wb + Vector3(0, 0, -1.5), "r": 3.2, "text": "Верстак — собрать самолёт", "cb": open_builder})

	# Стол с ноутбуком
	var lp = Vector3(15, 0, 10)
	_solid(Vector3(3, 0.1, 1.6), wood, lp + Vector3(0, 0.95, 0))
	for sx in [-1.3, 1.3]:
		for sz in [-0.6, 0.6]:
			PlaneBuilder.add_mesh(self, PlaneBuilder.box(Vector3(0.1, 0.95, 0.1)), dark, lp + Vector3(sx, 0.47, sz))
	_collider(lp + Vector3(0, 0.5, 0), Vector3(3, 1, 1.6))
	PlaneBuilder.add_mesh(self, PlaneBuilder.box(Vector3(1.2, 0.05, 0.8)), dark, lp + Vector3(0, 1.03, 0))
	var scr = PlaneBuilder.add_mesh(self, PlaneBuilder.box(Vector3(1.2, 0.8, 0.04)), _emissive(Color(0.95, 0.97, 1.0), 1.2), lp + Vector3(0, 1.43, 0.42), Vector3(-0.25, PI, 0))
	scr.name = "LaptopScreen"
	var sl = _label3d("крутомаркет", lp + Vector3(0, 1.5, 0.38), 40, Color("ff6b1a"))
	sl.rotation = Vector3(0.25, PI, 0)
	sl.outline_size = 0
	_label3d("НОУТБУК", lp + Vector3(0, 2.4, 0), 60, Color(0.7, 0.85, 1.0), true)
	interactables.append({"pos": lp + Vector3(0, 0, -1.4), "r": 3.0, "text": "Ноутбук — магазин КрутоМаркет", "cb": open_shop})

	# Доска с картой на левой стене
	var bp = Vector3(-34.6, 4.5, -6)
	PlaneBuilder.add_mesh(self, PlaneBuilder.box(Vector3(0.2, 4.4, 7.4)), wood, bp)
	PlaneBuilder.add_mesh(self, PlaneBuilder.box(Vector3(0.1, 3.8, 6.8)), PlaneBuilder.mat(Color("1d5a85")), bp + Vector3(0.12, 0, 0))
	var rng = RandomNumberGenerator.new()
	rng.seed = 3
	for i in 9:
		PlaneBuilder.add_mesh(self, PlaneBuilder.cylinder(0.25, 0.3, 0.05, 10), PlaneBuilder.mat(Color("d8c38f")), bp + Vector3(0.18, rng.randf_range(-1.5, 1.5), rng.randf_range(-3, 3)), Vector3(0, 0, PI / 2))
	var ml = _label3d("КАРТА ЗОН", bp + Vector3(0.3, 2.6, 0), 80, UI.ACCENT)
	ml.rotation.y = PI / 2
	interactables.append({"pos": Vector3(-32, 0, -6), "r": 3.5, "text": "Карта — выбрать зону и вылететь", "cb": open_map})

	# Картина на задней стене — портал к Жене
	var pp = Vector3(14, 5.5, 24.6)
	PlaneBuilder.add_mesh(self, PlaneBuilder.box(Vector3(4.4, 3.4, 0.2)), PlaneBuilder.mat(Color("b08d57"), 0.6, 0.4), pp)
	PlaneBuilder.add_mesh(self, PlaneBuilder.box(Vector3(3.9, 2.9, 0.05)), PlaneBuilder.mat(Color(0.12, 0.1, 0.16)), pp + Vector3(0, 0, -0.12))
	PlaneBuilder.add_mesh(self, PlaneBuilder.box(Vector3(1.4, 0.9, 0.03)), _emissive(Color(0.4, 0.9, 1.0), 1.5), pp + Vector3(0.7, 0.2, -0.15))
	PlaneBuilder.add_mesh(self, PlaneBuilder.box(Vector3(0.6, 1.0, 0.03)), PlaneBuilder.mat(Color(0.3, 0.3, 0.38)), pp + Vector3(-0.5, -0.4, -0.15))
	PlaneBuilder.add_mesh(self, PlaneBuilder.sphere(0.25, 10), PlaneBuilder.mat(Color(0.96, 0.8, 0.67)), pp + Vector3(-0.5, 0.3, -0.16), Vector3.ZERO, Vector3(1, 1, 0.1))
	PlaneBuilder.add_mesh(self, PlaneBuilder.box(Vector3(2.4, 0.08, 0.03)), PlaneBuilder.mat(Color(0.45, 0.3, 0.2)), pp + Vector3(0.4, -0.35, -0.15))
	var lamp = SpotLight3D.new()
	lamp.position = pp + Vector3(0, 2.5, -1.5)
	lamp.rotation = Vector3(-1.2, 0, 0)
	lamp.light_energy = 3.0
	lamp.spot_range = 6
	add_child(lamp)
	interactables.append({"pos": Vector3(14, 0, 22.5), "r": 3.0, "text": "Странная картина... Заглянуть внутрь", "cb": _enter_room})

	# Ящики, бочки, огнетушитель
	_solid(Vector3(2, 2, 2), wood, Vector3(26, 1, 20))
	_solid(Vector3(2, 2, 2), wood, Vector3(28.4, 1, 21))
	PlaneBuilder.add_mesh(self, PlaneBuilder.box(Vector3(2, 2, 2)), wood, Vector3(27, 3, 20.5))
	for i in 3:
		PlaneBuilder.add_mesh(self, PlaneBuilder.cylinder(0.7, 0.7, 1.8, 12), red, Vector3(-28 + i * 1.6, 0.9, -18))
	_collider(Vector3(-26.4, 0.9, -18), Vector3(5, 1.8, 1.6))
	PlaneBuilder.add_mesh(self, PlaneBuilder.cylinder(0.2, 0.2, 0.8, 10), red, Vector3(-34.4, 1.0, 12))
	# Плакат
	var poster = _label3d("ЛЕТАЙ ВЫСОКО\nСТРЕЛЯЙ МЕТКО\nВОЗВРАЩАЙСЯ\nНА БАЗУ!", Vector3(-6, 7, 24.6), 70, Color("f2c14e"))
	poster.rotation.y = PI

	# Камера для верстака (облёт самолёта)
	orbit_cam = Camera3D.new()
	orbit_cam.fov = 50
	add_child(orbit_cam)
	marker = MeshInstance3D.new()
	marker.mesh = PlaneBuilder.sphere(0.55, 12)
	var mm = _emissive(Color(1.0, 0.85, 0.2), 3.0)
	mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mm.albedo_color.a = 0.7
	mm.no_depth_test = true
	marker.material_override = mm
	marker.visible = false


func _build_room() -> void:
	# Комната Жени (внутри картины). Стоит далеко, чтобы не мешать ангару.
	var o = ROOM
	var wallp = PlaneBuilder.mat(Color(0.33, 0.3, 0.42), 0.0, 0.9)
	var floor_m = PlaneBuilder.mat(Color(0.45, 0.32, 0.22), 0.0, 0.8)
	var wood = PlaneBuilder.mat(Color(0.5, 0.35, 0.22), 0.0, 0.7)
	var dark = PlaneBuilder.mat(Color(0.12, 0.12, 0.14), 0.3, 0.6)
	_solid(Vector3(12, 0.2, 12), floor_m, o + Vector3(0, -0.1, 0))
	_solid(Vector3(12, 5, 0.3), wallp, o + Vector3(0, 2.5, -6))
	_solid(Vector3(12, 5, 0.3), wallp, o + Vector3(0, 2.5, 6))
	_solid(Vector3(0.3, 5, 12), wallp, o + Vector3(-6, 2.5, 0))
	_solid(Vector3(0.3, 5, 12), wallp, o + Vector3(6, 2.5, 0))
	PlaneBuilder.add_mesh(self, PlaneBuilder.box(Vector3(12, 0.2, 12)), wallp, o + Vector3(0, 5, 0))
	# Окно с ночным небом
	PlaneBuilder.add_mesh(self, PlaneBuilder.box(Vector3(3, 1.8, 0.05)), _emissive(Color(0.15, 0.2, 0.45), 1.0), o + Vector3(-2.5, 3, -5.8))
	for i in 12:
		PlaneBuilder.add_mesh(self, PlaneBuilder.sphere(0.03, 4), _emissive(Color.WHITE, 3.0), o + Vector3(-2.5 + randf_range(-1.3, 1.3), 3 + randf_range(-0.75, 0.75), -5.75))
	# Стол, компьютер, кресло
	var dp = o + Vector3(2, 0, -4.6)
	_solid(Vector3(3.2, 0.1, 1.4), wood, dp + Vector3(0, 0.9, 0))
	_collider(dp + Vector3(0, 0.45, 0), Vector3(3.2, 0.9, 1.4))
	PlaneBuilder.add_mesh(self, PlaneBuilder.box(Vector3(0.1, 0.9, 1.3)), wood, dp + Vector3(-1.5, 0.45, 0))
	PlaneBuilder.add_mesh(self, PlaneBuilder.box(Vector3(0.1, 0.9, 1.3)), wood, dp + Vector3(1.5, 0.45, 0))
	PlaneBuilder.add_mesh(self, PlaneBuilder.box(Vector3(1.6, 1.0, 0.08)), dark, dp + Vector3(0, 1.6, -0.4))
	PlaneBuilder.add_mesh(self, PlaneBuilder.box(Vector3(1.5, 0.9, 0.02)), _emissive(Color(0.05, 0.12, 0.08), 1.0), dp + Vector3(0, 1.6, -0.35))
	var code = _label3d("func _ready():\n    make_game_cool()\n    add_planes(9000)\n    # TODO: облака\n    give_coins(player)", dp + Vector3(0, 1.62, -0.33), 22, Color(0.3, 1.0, 0.45))
	code.outline_size = 0
	code.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	PlaneBuilder.add_mesh(self, PlaneBuilder.box(Vector3(1.0, 0.05, 0.35)), dark, dp + Vector3(0, 0.98, 0.2))
	PlaneBuilder.add_mesh(self, PlaneBuilder.box(Vector3(0.6, 0.6, 0.4)), _emissive(Color(1.0, 0.3, 0.8), 1.5), dp + Vector3(1.9, 0.3, 0))
	var chair = o + Vector3(2, 0, -3.3)
	PlaneBuilder.add_mesh(self, PlaneBuilder.box(Vector3(0.8, 0.1, 0.8)), dark, chair + Vector3(0, 0.6, 0))
	PlaneBuilder.add_mesh(self, PlaneBuilder.box(Vector3(0.8, 1.0, 0.1)), dark, chair + Vector3(0, 1.1, 0.4))
	PlaneBuilder.add_mesh(self, PlaneBuilder.cylinder(0.05, 0.05, 0.6, 6), dark, chair + Vector3(0, 0.3, 0))
	# Полка, плакаты, коврик
	_solid(Vector3(0.5, 3, 2.4), wood, o + Vector3(-5.6, 1.5, 2))
	for i in 8:
		PlaneBuilder.add_mesh(self, PlaneBuilder.box(Vector3(0.35, 0.5, 0.15)), PlaneBuilder.mat(Color.from_hsv(randf(), 0.6, 0.8)), o + Vector3(-5.3, 0.6 + (i / 4) * 1.0, 1.2 + (i % 4) * 0.5))
	PlaneBuilder.add_mesh(self, PlaneBuilder.cylinder(2.0, 2.0, 0.02, 24), PlaneBuilder.mat(Color(0.6, 0.2, 0.25)), o + Vector3(0, 0.01, 1))
	var p1 = _label3d("SOMOLOT\nv0.3", o + Vector3(5.8, 3, 0), 60, Color("f2c14e"))
	p1.rotation.y = -PI / 2
	# Картина-дверь обратно в ангар
	var back = o + Vector3(0, 2.2, 5.8)
	PlaneBuilder.add_mesh(self, PlaneBuilder.box(Vector3(3, 2.4, 0.1)), PlaneBuilder.mat(Color("b08d57"), 0.6, 0.4), back)
	PlaneBuilder.add_mesh(self, PlaneBuilder.box(Vector3(2.6, 2.0, 0.05)), _emissive(Color(0.45, 0.72, 0.95), 1.0), back + Vector3(0, 0, -0.06))
	PlaneBuilder.add_mesh(self, PlaneBuilder.box(Vector3(1.6, 0.3, 0.03)), PlaneBuilder.mat(Color(0.6, 0.6, 0.65)), back + Vector3(0, -0.3, -0.1))
	interactables.append({"pos": o + Vector3(0, 0, 4.2), "r": 2.5, "text": "Вернуться в ангар через картину", "cb": _leave_room})
	# Свет
	var lamp = OmniLight3D.new()
	lamp.position = o + Vector3(0, 4.2, 0)
	lamp.light_color = Color(1.0, 0.85, 0.65)
	lamp.light_energy = 1.6
	lamp.omni_range = 12
	lamp.shadow_enabled = true
	add_child(lamp)
	var glow = OmniLight3D.new()
	glow.position = dp + Vector3(0, 1.6, 0.3)
	glow.light_color = Color(0.4, 1.0, 0.6)
	glow.light_energy = 1.0
	glow.omni_range = 4
	add_child(glow)
	# Женя за компьютером
	jenya = Node3D.new()
	jenya.position = chair + Vector3(0, 0.15, 0)
	add_child(jenya)
	jenya_figure = PlaneBuilder.build_pilot(Color(0.25, 0.45, 0.35), "npc_jenya")
	jenya.add_child(jenya_figure)
	if jenya_figure.has_meta("limbs"):
		var l = jenya_figure.get_meta("limbs")
		jenya_figure.position.y = -0.45
		l["leg_l"].rotation.x = PI / 2
		l["leg_r"].rotation.x = PI / 2
		l["arm_l"].rotation.x = 1.2
		l["arm_r"].rotation.x = 1.2
	var jl = Label3D.new()
	jl.text = "Женя"
	jl.position = Vector3(0, 2.5, 0)
	jl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	jl.font_size = 48
	jl.outline_size = 10
	jl.pixel_size = 0.006
	jl.modulate = Color(0.5, 1.0, 0.7)
	jenya.add_child(jl)
	_collider(chair + Vector3(0, 0.9, 0), Vector3(0.9, 1.8, 0.9))
	interactables.append({"pos": chair + Vector3(0, 0, 1.2), "r": 2.6, "text": "Поговорить с Женей", "cb": _talk_jenya})


func _spawn_npcs() -> void:
	for d in GameData.NPCS:
		var color = Color(0.55, 0.4, 0.3)
		if d["pilot"] != "":
			color = GameData.find_pilot(d["pilot"])["color"]
		var n = NpcScript.new()
		add_child(n)
		n.global_position = d["pos"]
		n.setup(d, color, walker)
		npcs.append(n)
		interactables.append({"pos": d["pos"], "r": 2.8, "text": "Поговорить: " + d["name"], "cb": talk_to.bind(n)})


func _rebuild_plane() -> void:
	if plane_node:
		if marker.get_parent():
			marker.get_parent().remove_child(marker)
		plane_node.queue_free()
	plane_node = PlaneBuilder.build(Save.data["build"], null, Save.pilot()["color"])
	var info = plane_node.get_meta("info")
	plane_node.position = Vector3(0, 1.5 + info["rad"], 0)
	plane_node.rotation.y = -0.6
	platform.add_child(plane_node)
	info["body"].add_child(marker)


func _show_marker(mount: String) -> void:
	var info = plane_node.get_meta("info")
	if info["mount_points"].has(mount):
		marker.position = info["mount_points"][mount]
		marker.visible = true


# --- Интерфейс --------------------------------------------------------------

func _build_ui() -> void:
	var layer = CanvasLayer.new()
	add_child(layer)
	ui_root = Control.new()
	ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.theme = UI.make_theme()
	layer.add_child(ui_root)

	coins_label = UI.label("", 28, UI.ACCENT)
	coins_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	coins_label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	coins_label.offset_right = -24
	coins_label.offset_top = 14
	coins_label.add_theme_color_override("font_outline_color", Color.BLACK)
	coins_label.add_theme_constant_override("outline_size", 6)
	ui_root.add_child(coins_label)
	hint_label = UI.label("WASD — ходить · Shift — бег · Пробел — прыжок · E — действие · Esc — меню", 15, Color(1, 1, 1, 0.75))
	hint_label.position = Vector2(20, 16)
	hint_label.add_theme_color_override("font_outline_color", Color.BLACK)
	hint_label.add_theme_constant_override("outline_size", 5)
	ui_root.add_child(hint_label)

	prompt_label = UI.label("", 24, Color.WHITE)
	prompt_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	prompt_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	prompt_label.offset_top = 90
	prompt_label.add_theme_stylebox_override("normal", UI.flat(Color(0, 0, 0, 0.6), 10, 12))
	prompt_label.visible = false
	ui_root.add_child(prompt_label)

	builder = BuilderScript.new()
	builder.visible = false
	builder.changed.connect(_on_build_changed)
	builder.closed.connect(close_panel)
	builder.highlight.connect(_show_marker)
	ui_root.add_child(builder)

	shop = ShopScript.new()
	shop.visible = false
	shop.closed.connect(close_panel)
	shop.bought.connect(_update_coins)
	ui_root.add_child(shop)

	dialog = DialogScript.new()
	ui_root.add_child(dialog)
	dialog.closed.connect(close_panel)

	map_panel = PanelContainer.new()
	map_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	map_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	map_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	map_panel.custom_minimum_size = Vector2(560, 0)
	map_panel.visible = false
	ui_root.add_child(map_panel)
	var mv = VBoxContainer.new()
	mv.add_theme_constant_override("separation", 10)
	map_panel.add_child(mv)
	mv.add_child(UI.label("КАРТА ЗОН", 30, UI.ACCENT))
	map_area = Panel.new()
	map_area.custom_minimum_size = Vector2(520, 340)
	map_area.add_theme_stylebox_override("panel", UI.flat(Color("1d5a85"), 12, 0, Color("3d8ec2")))
	mv.add_child(map_area)
	zone_info = UI.label("", 16)
	zone_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	zone_info.custom_minimum_size = Vector2(520, 0)
	mv.add_child(zone_info)
	var mh = HBoxContainer.new()
	mv.add_child(mh)
	var back_b = UI.button("Назад (Esc)", close_panel, 18)
	back_b.custom_minimum_size = Vector2(160, 64)
	mh.add_child(back_b)
	var go = UI.big_button("ВЫЛЕТ!", _launch)
	go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mh.add_child(go)

	pause_panel = PanelContainer.new()
	pause_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	pause_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	pause_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	pause_panel.custom_minimum_size = Vector2(460, 0)
	pause_panel.visible = false
	ui_root.add_child(pause_panel)
	var pv = VBoxContainer.new()
	pv.add_theme_constant_override("separation", 10)
	pause_panel.add_child(pv)
	pv.add_child(UI.label("МЕНЮ", 30, UI.ACCENT))
	pv.add_child(UI.button("Продолжить", close_panel, 20))
	pv.add_child(_slider("Музыка", "music_vol", 0.0, 1.0))
	pv.add_child(_slider("Звуки", "sfx_vol", 0.0, 1.0))
	pv.add_child(_slider("Чувствительность мыши", "mouse_sens", 0.3, 2.5))
	pv.add_child(UI.button("Сбросить прогресс", _reset, 15))
	pv.add_child(UI.button("Выйти из игры", func(): get_tree().quit(), 18))

	fade = ColorRect.new()
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade.color = Color(0, 0, 0, 0)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(fade)
	_update_coins()


func _slider(title: String, key: String, lo: float, hi: float) -> Control:
	var v = VBoxContainer.new()
	v.add_child(UI.label(title, 15))
	var s = HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = 0.05
	s.value = float(Save.data.get(key, 1.0))
	s.value_changed.connect(_on_slider.bind(key))
	v.add_child(s)
	return v


func _on_slider(v: float, key: String) -> void:
	Save.data[key] = v
	Save.save_game()
	Sfx.apply_volume()


func _update_coins() -> void:
	coins_label.text = "Монеты: %d" % Save.coins()


# --- Режимы -----------------------------------------------------------------

func _set_mode(m: String) -> void:
	mode = m
	walker.enabled = m == "walk"
	prompt_label.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if m == "walk" else Input.MOUSE_MODE_VISIBLE
	hint_label.visible = m == "walk"


func close_panel() -> void:
	builder.visible = false
	shop.visible = false
	map_panel.visible = false
	pause_panel.visible = false
	dialog.visible = false
	marker.visible = false
	walker.cam.current = true
	for n in npcs:
		n.talking = false
	_update_coins()
	_set_mode("walk")


func open_builder() -> void:
	_set_mode("builder")
	builder.refresh()
	builder.visible = true
	orbit_cam.current = true
	_update_orbit()


func open_shop() -> void:
	_set_mode("shop")
	shop.refresh()
	shop.visible = true


func open_map() -> void:
	_set_mode("map")
	_fill_map()
	map_panel.visible = true


func _open_pause() -> void:
	_set_mode("pause")
	pause_panel.visible = true


func _on_build_changed() -> void:
	_rebuild_plane()


func _launch() -> void:
	Sfx.play("click")
	Save.save_game()
	launch_requested.emit()


func _reset() -> void:
	Save.reset()
	_rebuild_plane()
	close_panel()


func _fill_map() -> void:
	UI.clear(map_area)
	var w = 520.0
	var h = 340.0
	var rng = RandomNumberGenerator.new()
	rng.seed = 5
	for i in 20:
		var isl = Panel.new()
		var r = rng.randf_range(6, 16)
		isl.add_theme_stylebox_override("panel", UI.flat(Color("d8c38f"), int(r), 0, Color("5e9e4f")))
		isl.size = Vector2(r * 2, r * 1.5)
		isl.position = Vector2(rng.randf_range(10, w - 40), rng.randf_range(10, h - 40))
		isl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		map_area.add_child(isl)
	var base = UI.label("База", 13, Color.WHITE)
	base.position = Vector2(14, h - 28)
	map_area.add_child(base)
	for z in GameData.ZONES:
		var unlocked = Save.data["zones"].has(z["id"])
		var stars = ""
		for i in int(z["diff"]):
			stars += "*"
		var b = UI.button("%s %s" % [z["name"], stars] if unlocked else "Закрыто", _on_zone.bind(z["id"]), 15)
		b.disabled = not unlocked
		b.position = Vector2(z["pos"].x * w - 80, z["pos"].y * h - 20)
		b.custom_minimum_size = Vector2(160, 42)
		if Save.data["zone"] == z["id"]:
			b.add_theme_stylebox_override("normal", UI.flat(Color("d9822b"), 8, 8, Color.WHITE))
		map_area.add_child(b)
	var zz = Save.zone()
	var goal = int(zz["goal"])
	zone_info.text = "%s — сложность %d\n%s\nВрагов в небе: до %d · Союзников: %d · Награда x%.1f%s" % [zz["name"], zz["diff"], zz["desc"], zz["max_enemies"], zz["allies"], zz["reward"],
		("\nСбей %d врагов, чтобы открыть следующую зону." % goal) if goal > 0 else ""]


func _on_zone(id: String) -> void:
	Sfx.play("click")
	Save.data["zone"] = id
	Save.save_game()
	_fill_map.call_deferred()


# --- Разговоры --------------------------------------------------------------

func talk_to(npc) -> void:
	_set_mode("dialog")
	npc.talking = true
	var d = npc.data
	var color = npc.name_label.modulate
	dialog.open(d["name"], color, d.get("pitch", 1.0))
	var g = d["greet"]
	dialog.say(g[randi() % g.size()], _npc_choices(npc))


func _npc_choices(npc) -> Array:
	var d = npc.data
	var c = []
	c.append(["Расскажи анекдот", func(): dialog.say(GameData.JOKES[randi() % GameData.JOKES.size()], _npc_choices(npc))])
	c.append(["Как дела?", func(): dialog.say(d["talk"][randi() % d["talk"].size()], _npc_choices(npc))])
	c.append(["Дай совет", func(): dialog.say(GameData.TIPS[randi() % GameData.TIPS.size()], _npc_choices(npc))])
	if d["pilot"] != "":
		var p = GameData.find_pilot(d["pilot"])
		if Save.data["pilot"] == p["id"]:
			pass
		elif Save.data["pilots"].has(p["id"]):
			c.append(["Полетели вместе!", _pick_pilot.bind(npc, p)])
		else:
			c.append(["Нанять (%d монет)" % p["price"], _hire_pilot.bind(npc, p)])
	c.append(["Пока!", dialog.close])
	return c


func _pick_pilot(npc, p: Dictionary) -> void:
	Save.data["pilot"] = p["id"]
	Save.save_game()
	_rebuild_plane()
	walker.set_color(p["color"])
	dialog.say("Отлично! Теперь в кабине я. Мой бонус: %s." % p["perk"], _npc_choices(npc))


func _hire_pilot(npc, p: Dictionary) -> void:
	if Save.coins() < p["price"]:
		Sfx.play("error")
		dialog.say("Хм, у тебя всего %d монет, а я стою %d. Слетай, заработай и приходи!" % [Save.coins(), p["price"]], _npc_choices(npc))
		return
	Save.add_coins(-int(p["price"]))
	Save.data["pilots"][p["id"]] = true
	Sfx.play("buy")
	_update_coins()
	_pick_pilot(npc, p)


func _talk_jenya() -> void:
	_set_mode("dialog")
	var j = GameData.JENYA
	dialog.open(j["name"], Color(0.5, 1.0, 0.7), j["pitch"])
	dialog.say(j["greet"], _jenya_choices())
	jenya.look_at(walker.global_position * Vector3(1, 0, 1) + Vector3(0, jenya.global_position.y, 0), Vector3.UP)


func _jenya_choices() -> Array:
	var c = []
	for t in GameData.JENYA["topics"]:
		c.append([t["q"], _jenya_answer.bind(t)])
	c.append(["Пока, Женя!", dialog.close])
	return c


func _jenya_answer(t: Dictionary) -> void:
	var a = t["a"]
	if t["q"] == "Расскажи анекдот":
		a = "Программист заходит в ангар... и не выходит. Потому что дверь не закодили. Ха! Это про меня."
		if randf() < 0.5:
			a = GameData.JOKES[randi() % GameData.JOKES.size()]
	elif t["q"] == "Можно мне монет?":
		if not Save.data.get("jenya_gift", false):
			Save.data["jenya_gift"] = true
			Save.add_coins(1000)
			Save.save_game()
			_update_coins()
			Sfx.play("buy")
			a = "Ладно, держи 1000 монет. Я просто поменял одну цифру в коде. Только никому не говори!"
		else:
			a = "Эй, я уже давал! Если буду раздавать всем, экономика игры сломается. Мне потом чинить."
	dialog.say(a, _jenya_choices())


# --- Комната в картине --------------------------------------------------------

func _teleport(pos: Vector3, yaw: float, music: String) -> void:
	_set_mode("busy")
	var tw = create_tween()
	tw.tween_property(fade, "color:a", 1.0, 0.35)
	await tw.finished
	walker.global_position = pos
	walker.velocity = Vector3.ZERO
	walker.cam_yaw = yaw
	Sfx.music(music)
	var tw2 = create_tween()
	tw2.tween_property(fade, "color:a", 0.0, 0.45)
	_set_mode("walk")


func _enter_room() -> void:
	in_room = true
	Sfx.play("slowmo", 0.6)
	_teleport(ROOM + Vector3(0, 0.1, 3.5), 0.0, "music_room")


func _leave_room() -> void:
	in_room = false
	_teleport(Vector3(14, 0.1, 21), 0.0, "music_hangar")


# --- Цикл ---------------------------------------------------------------------

func _process(delta: float) -> void:
	if mode == "builder":
		if not orbit_drag:
			orbit_yaw += delta * 0.1
		_update_orbit()
		if plane_node:
			PlaneBuilder.spin_props(plane_node, 6.0, delta)
		marker.scale = Vector3.ONE * (1.0 + 0.2 * sin(Time.get_ticks_msec() * 0.008))
		return
	if plane_node:
		PlaneBuilder.spin_props(plane_node, 3.0, delta)
	if mode != "walk":
		return
	# Ищем, с чем рядом стоит игрок
	current = null
	var best = 999.0
	var wp = walker.global_position
	for it in interactables:
		var d = Vector2(wp.x - it["pos"].x, wp.z - it["pos"].z).length()
		if d < it["r"] and d < best:
			best = d
			current = it
	if current:
		prompt_label.text = "[E]  " + current["text"]
		prompt_label.visible = true
	else:
		prompt_label.visible = false


func _update_orbit() -> void:
	var target = Vector3(0, 2.5, 0)
	var off = Vector3(sin(orbit_yaw) * cos(orbit_pitch), sin(orbit_pitch), cos(orbit_yaw) * cos(orbit_pitch)) * orbit_dist
	orbit_cam.position = target + off
	orbit_cam.look_at(target, Vector3.UP)
	orbit_cam.h_offset = 0.6


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if mode == "walk":
			_open_pause()
		elif mode == "dialog":
			dialog.close()
		elif mode != "busy":
			close_panel()
		get_viewport().set_input_as_handled()
		return
	if mode == "walk" and event.is_action_pressed("interact") and current != null:
		Sfx.play("click")
		current["cb"].call()
		get_viewport().set_input_as_handled()
		return
	if mode == "builder":
		if event is InputEventMouseButton:
			if event.button_index == MOUSE_BUTTON_LEFT:
				orbit_drag = event.pressed
			elif event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
				orbit_dist = max(10.0, orbit_dist - 1.5)
			elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
				orbit_dist = min(40.0, orbit_dist + 1.5)
		elif event is InputEventMouseMotion and orbit_drag:
			orbit_yaw -= event.relative.x * 0.008
			orbit_pitch = clamp(orbit_pitch + event.relative.y * 0.005, 0.05, 1.2)
