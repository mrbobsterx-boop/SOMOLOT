extends Node3D
## NPC в ангаре: стоит, поворачивается к игроку, здоровается,
## когда подходишь, над головой — имя и облачко с репликой.

var data: Dictionary
var figure: Node3D
var name_label: Label3D
var bubble: Label3D
var bubble_t = 0.0
var phase = 0.0
var talking = false
var greeted = false
var home_yaw = 0.0
var walker: Node3D


func setup(d: Dictionary, color: Color, w: Node3D) -> void:
	data = d
	walker = w
	figure = PlaneBuilder.build_pilot(color, "npc_" + d["id"])
	add_child(figure)
	home_yaw = randf() * TAU
	figure.rotation.y = home_yaw
	phase = randf() * 10.0
	name_label = Label3D.new()
	name_label.text = d["name"]
	name_label.position = Vector3(0, 2.75, 0)
	name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	name_label.font_size = 48
	name_label.outline_size = 10
	name_label.modulate = color.lightened(0.3)
	name_label.pixel_size = 0.006
	add_child(name_label)
	bubble = Label3D.new()
	bubble.position = Vector3(0, 3.2, 0)
	bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	bubble.font_size = 40
	bubble.outline_size = 12
	bubble.pixel_size = 0.005
	bubble.width = 600
	bubble.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bubble.visible = false
	add_child(bubble)
	# Невидимое препятствие, чтобы сквозь NPC нельзя было пройти
	var body = StaticBody3D.new()
	var cs = CollisionShape3D.new()
	var cap = CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.9
	cs.shape = cap
	cs.position = Vector3(0, 0.95, 0)
	body.add_child(cs)
	add_child(body)


func say(text: String, time: float = 3.0) -> void:
	bubble.text = text
	bubble.visible = true
	bubble_t = time


func _process(delta: float) -> void:
	phase += delta * 2.0
	var d = 999.0
	if walker and walker.is_inside_tree():
		d = walker.global_position.distance_to(global_position)
	# Повернуться к игроку, если он рядом
	if d < 7.0:
		var to = walker.global_position - global_position
		var yaw = atan2(-to.x, -to.z)
		figure.rotation.y = lerp_angle(figure.rotation.y, yaw, 4.0 * delta)
		if not greeted:
			greeted = true
			var g = data["greet"]
			say(g[randi() % g.size()])
			Sfx.voice(data.get("pitch", 1.0))
	else:
		figure.rotation.y = lerp_angle(figure.rotation.y, home_yaw, 1.0 * delta)
		if d > 12.0:
			greeted = false
	if bubble_t > 0.0:
		bubble_t -= delta
		if bubble_t <= 0.0:
			bubble.visible = false
	PlaneBuilder.animate_pilot(figure, phase, 0.0, talking or bubble_t > 0.0)
