extends Node3D
## Взрыв: вспышка-шар, дым и обломки. Сам удаляется.

var size = 2.0
var t = 0.0
var duration = 1.4
var fire: MeshInstance3D
var fire_mat: StandardMaterial3D
var smoke: MeshInstance3D
var smoke_mat: StandardMaterial3D
var debris = []
var light: OmniLight3D


func setup(s: float) -> void:
	size = s
	Sfx.play_at("explosion", global_position, clamp(0.4 + s * 0.2, 0.3, 1.0))
	fire_mat = StandardMaterial3D.new()
	fire_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fire_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fire_mat.albedo_color = Color(1.0, 0.75, 0.3, 1.0)
	fire = PlaneBuilder.add_mesh(self, PlaneBuilder.sphere(1.0, 16), fire_mat)
	smoke_mat = StandardMaterial3D.new()
	smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smoke_mat.albedo_color = Color(0.2, 0.2, 0.22, 0.0)
	smoke_mat.roughness = 1.0
	smoke = PlaneBuilder.add_mesh(self, PlaneBuilder.sphere(1.0, 12), smoke_mat)
	var dmat = PlaneBuilder.mat(Color(0.15, 0.15, 0.15), 0.5, 0.6)
	for i in int(4 + size * 2):
		var b = PlaneBuilder.add_mesh(self, PlaneBuilder.box(Vector3(0.4, 0.2, 0.6) * size * 0.5), dmat)
		var v = Vector3(randf_range(-1, 1), randf_range(-0.2, 1.2), randf_range(-1, 1)).normalized() * randf_range(10, 25) * size * 0.5
		debris.append({"node": b, "vel": v, "spin": Vector3(randf(), randf(), randf()) * 8.0})
	light = OmniLight3D.new()
	light.light_color = Color(1.0, 0.6, 0.25)
	light.omni_range = 30.0 * size
	light.light_energy = 6.0
	add_child(light)


func _process(delta: float) -> void:
	t += delta
	var k = t / duration
	if k >= 1.0:
		queue_free()
		return
	var fk = clamp(t / 0.35, 0.0, 1.0)
	fire.scale = Vector3.ONE * size * (0.5 + fk * 2.5)
	fire_mat.albedo_color = Color(1.0, 0.75 - fk * 0.4, 0.3 - fk * 0.2, 1.0 - fk)
	smoke.scale = Vector3.ONE * size * (1.0 + k * 3.5)
	smoke.position.y = k * 6.0 * size
	smoke_mat.albedo_color.a = sin(k * PI) * 0.55
	light.light_energy = max(0.0, 6.0 * (1.0 - fk))
	for d in debris:
		d["vel"] += Vector3.DOWN * 30.0 * delta
		d["node"].position += d["vel"] * delta
		d["node"].rotation += d["spin"] * delta
