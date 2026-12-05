extends SceneTree
# Local-only composition smoke test; converted assets are never committed.
func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var camera := Camera3D.new()
	world.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 12.0
	camera.position = Vector3(8, 8, 8)
	camera.look_at(Vector3.ZERO)
	camera.current = true
	var light := DirectionalLight3D.new()
	world.add_child(light)
	light.rotation_degrees = Vector3(-55, -35, 0)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(12, 12)
	floor_mesh.mesh = plane
	world.add_child(floor_mesh)
	var names := ["box", "bench-engineering-L1", "body-upper-tshirtM"]
	for i in range(names.size()):
		var packed := load("res://" + names[i] + ".glb") as PackedScene
		if packed == null:
			push_error("Missing imported model: " + names[i])
			quit(1)
			return
		var model := packed.instantiate() as Node3D
		if model == null:
			quit(1)
			return
		world.add_child(model)
		model.position = Vector3(float(i - 1) * 2.5, 0, 0)
	await process_frame
	if not camera.is_current() or world.get_child_count() != 6:
		quit(1)
		return
	# Exercise a deterministic movement step on the imported character root.
	var character := world.get_child(5) as Node3D
	var start := character.position
	var direction := Vector3(1, 0, -1).normalized()
	var speed := 3.0
	var delta := 0.25
	character.position += direction * speed * delta
	if not is_equal_approx(character.position.distance_to(start), speed * delta):
		push_error("Character movement distance mismatch")
		quit(1)
		return
	if not is_equal_approx(character.position.y, start.y):
		push_error("Character movement changed floor height")
		quit(1)
		return
	# Release the scene before shutting down the headless renderer.
	world.queue_free()
	await process_frame
	await process_frame
	print("GODOT_SCENE_PASS models=3 camera=orthographic movement=0.75")
	quit(0)
