extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var packed := load("res://world.tscn") as PackedScene
	if packed == null:
		quit(1)
		return
	var world := packed.instantiate()
	root.add_child(world)
	await physics_frame
	var player := world.get_node_or_null("Survivor") as CharacterBody3D
	var camera := root.get_camera_3d()
	if player == null or camera == null or camera.projection != Camera3D.PROJECTION_ORTHOGONAL:
		push_error("Missing player or orthographic camera")
		quit(1)
		return
	for label in ["Ground", "Workshop", "Crate"]:
		var body := world.get_node_or_null(label) as StaticBody3D
		if body == null or body.get_child_count() != 2:
			push_error("Missing static collider: " + label)
			quit(1)
			return
	for i in range(10):
		await physics_frame
	var start := player.position
	var key := InputEventKey.new()
	key.physical_keycode = KEY_W
	key.pressed = true
	Input.parse_input_event(key)
	for i in range(31):
		await physics_frame
	var displacement := player.position - start
	key = InputEventKey.new()
	key.physical_keycode = KEY_W
	key.pressed = false
	Input.parse_input_event(key)
	for i in range(3):
		await physics_frame
	var stopped := player.position
	for i in range(10):
		await physics_frame
	if displacement.length() < 1.2 or displacement.length() > 1.8 or displacement.x >= 0 or displacement.z >= 0 or absf(displacement.y) > 0.05 or player.position.distance_to(stopped) > 0.05:
		push_error("WASD movement or release failed: " + str(displacement))
		quit(1)
		return
	print("LAB_MOVEMENT_PASS displacement=", displacement)
	# Approach the crate along its X axis with a real diagonal WASD input.
	player.position = Vector3(0, 0.9, 1)
	player.velocity = Vector3.ZERO
	for i in range(10):
		await physics_frame
	var d := InputEventKey.new()
	d.physical_keycode = KEY_D
	d.pressed = true
	Input.parse_input_event(d)
	var s := InputEventKey.new()
	s.physical_keycode = KEY_S
	s.pressed = true
	Input.parse_input_event(s)
	var hit_crate := false
	for i in range(90):
		await physics_frame
		for index in range(player.get_slide_collision_count()):
			var collider := player.get_slide_collision(index).get_collider()
			if collider == world.get_node("Crate"):
				hit_crate = true
	d.pressed = false
	Input.parse_input_event(d)
	s.pressed = false
	Input.parse_input_event(s)
	if not hit_crate or player.position.x < 0.9 or player.position.x > 1.2 or absf(player.position.z - 1.0) > 0.1:
		push_error("Crate collision failed: " + str(player.position))
		quit(1)
		return
	print("LAB_COLLISION_PASS position=", player.position)
	# Inject actual mouse events at projected object and empty ground positions.
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = camera.unproject_position(Vector3(-3, 0.9, -2))
	Input.parse_input_event(click)
	for i in range(4):
		await physics_frame
	if world.get("selected") != world.get_node("Workshop"):
		push_error("Mouse selection failed")
		quit(1)
		return
	click.pressed = false
	Input.parse_input_event(click)
	click = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = camera.unproject_position(Vector3(-4, 0, 3))
	Input.parse_input_event(click)
	for i in range(4):
		await physics_frame
	if world.get("selected") != null:
		push_error("Ground click did not clear selection")
		quit(1)
		return
	click.pressed = false
	Input.parse_input_event(click)
	print("LAB_SELECTION_PASS workshop=1 cleared=1")
	# Start on clear ground and inject a click at a reachable target.
	player.position = Vector3(0, 0.9, 0)
	player.velocity = Vector3.ZERO
	for i in range(5):
		await physics_frame
	var target := Vector3(-1, 0, 2)
	click = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = camera.unproject_position(target)
	Input.parse_input_event(click)
	for i in range(100):
		await physics_frame
	click.pressed = false
	Input.parse_input_event(click)
	var horizontal := Vector2(player.position.x, player.position.z)
	if horizontal.distance_to(Vector2(target.x, target.z)) > 0.15 or world.get("moving_to_target"):
		push_error("Click movement failed: " + str(player.position))
		quit(1)
		return
	print("LAB_CLICK_MOVE_PASS position=", player.position)
	# Route from one side of the crate to the other using a real click.
	player.position = Vector3(0, 0.9, 1)
	player.velocity = Vector3.ZERO
	for i in range(5):
		await physics_frame
	var destination := Vector3(4, 0, 1)
	click = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = camera.unproject_position(destination)
	Input.parse_input_event(click)
	var detour := false
	for i in range(240):
		await physics_frame
		if absf(player.position.z - 1.0) > 0.8:
			detour = true
	click.pressed = false
	Input.parse_input_event(click)
	if not detour or Vector2(player.position.x, player.position.z).distance_to(Vector2(4, 1)) > 0.15 or world.get("moving_to_target"):
		push_error("Obstacle navigation failed: " + str(player.position))
		quit(1)
		return
	print("LAB_NAVIGATION_PASS position=", player.position)
	world.queue_free()
	await process_frame
	print("LAB_CLIENT_PASS synthetic_world=1 player=1 colliders=3")
	quit(0)
