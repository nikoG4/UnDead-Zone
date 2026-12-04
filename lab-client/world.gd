extends Node3D

var player: CharacterBody3D
var camera: Camera3D
const SPEED := 3.0
const GRAVITY := 9.8

func _physics_process(delta: float) -> void:
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var right := camera.global_transform.basis.x
	right.y = 0.0
	var back := camera.global_transform.basis.z
	back.y = 0.0
	var direction := right.normalized() * input.x + back.normalized() * input.y
	player.velocity.x = direction.x * SPEED
	player.velocity.z = direction.z * SPEED
	if not player.is_on_floor():
		player.velocity.y -= GRAVITY * delta
	else:
		player.velocity.y = 0.0
	player.move_and_slide()

func _bind_movement() -> void:
	for action in {"move_left": KEY_A, "move_right": KEY_D, "move_forward": KEY_W, "move_back": KEY_S}:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		var event := InputEventKey.new()
		event.physical_keycode = {"move_left": KEY_A, "move_right": KEY_D, "move_forward": KEY_W, "move_back": KEY_S}[action]
		InputMap.action_add_event(action, event)


func _ready() -> void:
	_bind_movement()
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color("#26333b")
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color.WHITE
	environment.environment.ambient_light_energy = 0.65
	add_child(environment)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-55, -35, 0)
	light.shadow_enabled = true
	add_child(light)
	_box("Ground", Vector3(0, -0.25, 0), Vector3(12, 0.5, 12), Color("#526451"))
	_box("Workshop", Vector3(-3, 0.5, -2), Vector3(2, 1, 1), Color("#8c7458"))
	_box("Crate", Vector3(2, 0.5, 1), Vector3.ONE, Color("#a28b63"))
	player = CharacterBody3D.new()
	player.name = "Survivor"
	add_child(player)
	player.position = Vector3(0, 0.9, 0)
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.8
	shape.shape = capsule
	player.add_child(shape)
	var visual := MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = capsule.radius
	mesh.height = capsule.height
	visual.mesh = mesh
	visual.material_override = _material(Color("#e0b75e"))
	player.add_child(visual)
	camera = Camera3D.new()
	add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 12
	camera.position = Vector3(8, 8, 8)
	camera.look_at(Vector3.ZERO)
	camera.current = true

func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	return material

func _box(label: String, center: Vector3, size: Vector3, color: Color) -> void:
	var body := StaticBody3D.new()
	body.name = label
	add_child(body)
	body.position = center
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	var visual := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	visual.mesh = mesh
	visual.material_override = _material(color)
	body.add_child(visual)
