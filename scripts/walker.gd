extends CharacterBody3D
## Персонаж игрока в ангаре: ходит на WASD, Shift — бег, Пробел — прыжок,
## мышь крутит камеру (вид от третьего лица).

var cam: Camera3D
var pivot: Node3D
var arm: SpringArm3D
var figure: Node3D
var cam_yaw = PI
var cam_pitch = -0.25
var cam_dist = 4.5
var enabled = true
var phase = 0.0
var step_t = 0.0
const WALK = 5.0
const RUN = 9.0
const GRAVITY = 20.0


func _ready() -> void:
	var shape = CollisionShape3D.new()
	var cap = CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.9
	shape.shape = cap
	shape.position = Vector3(0, 0.95, 0)
	add_child(shape)
	figure = PlaneBuilder.build_pilot(Save.pilot()["color"], "player")
	add_child(figure)
	pivot = Node3D.new()
	pivot.position = Vector3(0, 1.7, 0)
	add_child(pivot)
	# Пружина: камера не проходит сквозь стены
	arm = SpringArm3D.new()
	arm.spring_length = cam_dist
	arm.margin = 0.3
	arm.position = Vector3(0.5, 0.2, 0)
	var sphere = SphereShape3D.new()
	sphere.radius = 0.25
	arm.shape = sphere
	arm.add_excluded_object(get_rid())
	pivot.add_child(arm)
	cam = Camera3D.new()
	cam.fov = 70
	cam.near = 0.05
	arm.add_child(cam)
	_apply_cam()


func set_color(c: Color) -> void:
	if figure:
		figure.queue_free()
	figure = PlaneBuilder.build_pilot(c, "player")
	add_child(figure)


func _apply_cam() -> void:
	pivot.rotation = Vector3(cam_pitch, cam_yaw, 0)
	arm.spring_length = cam_dist


func _unhandled_input(event: InputEvent) -> void:
	if not enabled:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var sens = 0.0025 * float(Save.data.get("mouse_sens", 1.0))
		cam_yaw -= event.relative.x * sens
		cam_pitch = clamp(cam_pitch - event.relative.y * sens, -1.2, 0.6)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			cam_dist = max(1.8, cam_dist - 0.5)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			cam_dist = min(9.0, cam_dist + 0.5)
		elif Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _physics_process(delta: float) -> void:
	var input = Vector2.ZERO
	if enabled:
		input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		var look = Vector2(Input.get_axis("look_left", "look_right"), Input.get_axis("look_up", "look_down"))
		cam_yaw -= look.x * 2.5 * delta
		cam_pitch = clamp(cam_pitch - look.y * 1.8 * delta, -1.2, 0.6)
	_apply_cam()
	var dir = (Basis(Vector3.UP, cam_yaw) * Vector3(input.x, 0, input.y))
	var spd = RUN if Input.is_action_pressed("run") and enabled else WALK
	velocity.x = dir.x * spd
	velocity.z = dir.z * spd
	if is_on_floor():
		if enabled and Input.is_action_just_pressed("jump"):
			velocity.y = 7.0
	else:
		velocity.y -= GRAVITY * delta
	move_and_slide()
	var moving = Vector2(velocity.x, velocity.z).length()
	if moving > 0.3:
		var target_yaw = atan2(-velocity.x, -velocity.z)
		figure.rotation.y = lerp_angle(figure.rotation.y, target_yaw, 10.0 * delta)
		phase += delta * moving * 1.6
		step_t -= delta * moving
		if step_t <= 0.0 and is_on_floor():
			step_t = 2.4
			Sfx.play("step", 0.5, 1.0, 0.15)
	else:
		phase += delta * 2.0
	PlaneBuilder.animate_pilot(figure, phase, clamp(moving / WALK, 0.0, 1.0))
