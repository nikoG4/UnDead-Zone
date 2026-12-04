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
	world.queue_free()
	await process_frame
	print("LAB_CLIENT_PASS synthetic_world=1 player=1 colliders=3")
	quit(0)
