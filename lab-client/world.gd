extends Node3D

var player: CharacterBody3D
var camera: Camera3D
var selected: StaticBody3D
var pending_click := Vector2.ZERO
var click_pending := false
var move_target := Vector3.ZERO
var moving_to_target := false
var status_label: Label
var route: Array[Vector3] = []
var grid := AStarGrid2D.new()
const CELL := 0.5

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		pending_click = event.position
		click_pending = true

func _select_at(screen: Vector2) -> void:
	var origin := camera.project_ray_origin(screen)
	var end := origin + camera.project_ray_normal(screen) * 100.0
	var query := PhysicsRayQueryParameters3D.create(origin, end)
	query.exclude = [player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if selected != null:
		var old_visual := selected.get_child(1) as MeshInstance3D
		(old_visual.material_override as StandardMaterial3D).emission_enabled = false
	selected = null
	var body := hit.get("collider") as StaticBody3D
	moving_to_target = false
	if body != null and body.name == "Ground":
		move_target = hit.position
		move_target.y = player.position.y
		moving_to_target = _plan_route(move_target)
	if body != null and body.name != "Ground":
		selected = body
		var visual := body.get_child(1) as MeshInstance3D
		var material := visual.material_override as StandardMaterial3D
		material.emission = Color("#ffd060")
		material.emission_enabled = true

const SPEED := 3.0
const GRAVITY := 9.8

func _physics_process(delta: float) -> void:
	if click_pending:
		click_pending = false
		_select_at(pending_click)
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var right := camera.global_transform.basis.x
	right.y = 0.0
	var back := camera.global_transform.basis.z
	back.y = 0.0
	var direction := right.normalized() * input.x + back.normalized() * input.y
	if input.length_squared() > 0.0:
		moving_to_target = false
		route.clear()
	elif moving_to_target:
		var offset := route[0] - player.position
		offset.y = 0.0
		if offset.length() <= 0.04:
			route.pop_front()
			moving_to_target = not route.is_empty()
		else:
			direction = offset.normalized() * minf(1.0, offset.length() / (SPEED * delta))
	player.velocity.x = direction.x * SPEED
	player.velocity.z = direction.z * SPEED
	if not player.is_on_floor():
		player.velocity.y -= GRAVITY * delta
	else:
		player.velocity.y = 0.0
	player.move_and_slide()
	if moving_to_target and player.is_on_wall():
		moving_to_target = false
	if status_label != null:
		var selection := "None" if selected == null else str(selected.name)
		var activity := "Moving" if direction.length_squared() > 0.0 else "Idle"
		status_label.text = "Survivor: %s   |   Selected: %s" % [activity, selection]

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
	_build_grid()
	_build_hud()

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

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(16, 16)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#18242de8")
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel", style)
	layer.add_child(panel)
	var stack := VBoxContainer.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(stack)
	var heading := Label.new()
	heading.text = "DEAD ZONE / REFUGE LAB"
	heading.add_theme_font_size_override("font_size", 20)
	heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(heading)
	status_label = Label.new()
	status_label.text = "Survivor: Idle   |   Selected: None"
	status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(status_label)
	var help := Label.new()
	help.text = "WASD / Click ground to move / Click object to select"
	help.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(help)

# Static synthetic refuge grid. Inflate obstacles for capsule clearance.
func _build_grid() -> void:
	grid.region = Rect2i(-10, -10, 21, 21)
	grid.cell_size = Vector2(CELL, CELL)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	grid.update()
	for body_name in ["Workshop", "Crate"]:
		var body := get_node(body_name) as StaticBody3D
		var collider := body.get_child(0) as CollisionShape3D
		var shape := collider.shape as BoxShape3D
		for x in range(-10, 11):
			for z in range(-10, 11):
				var p := Vector2(x, z) * CELL
				if absf(p.x - body.position.x) <= shape.size.x / 2.0 + 0.45 and absf(p.y - body.position.z) <= shape.size.z / 2.0 + 0.45:
					grid.set_point_solid(Vector2i(x, z))

func _plan_route(target: Vector3) -> bool:
	route.clear()
	var start := Vector2i(roundi(player.position.x / CELL), roundi(player.position.z / CELL))
	var finish := Vector2i(roundi(target.x / CELL), roundi(target.z / CELL))
	if not grid.is_in_boundsv(start) or not grid.is_in_boundsv(finish):
		return false
	if grid.is_point_solid(start) or grid.is_point_solid(finish):
		return false
	var points := grid.get_id_path(start, finish)
	if points.is_empty():
		return false
	for cell in points:
		route.append(Vector3(cell.x * CELL, player.position.y, cell.y * CELL))
	route.append(target)
	return true
