extends SceneTree

func _initialize() -> void:
    var failed := false
    for filename in ["box.glb", "bench-engineering-L1.glb", "body-upper-tshirtM.glb"]:
        var packed := load("res://" + filename) as PackedScene
        if packed == null:
            push_error("Cannot load " + filename)
            failed = true
            continue
        var instance := packed.instantiate()
        var counts := {"meshes": 0, "surfaces": 0, "skeletons": 0, "bones": 0}
        inspect_node(instance, counts)
        print(JSON.stringify({"file": filename, "counts": counts}))
        if counts.meshes == 0 or counts.surfaces == 0:
            failed = true
        if filename.begins_with("body-") and (counts.skeletons == 0 or counts.bones == 0):
            failed = true
        instance.free()
    if not failed:
        print("GODOT_PROBE_PASS")
    quit(1 if failed else 0)

func inspect_node(node: Node, counts: Dictionary) -> void:
    if node is MeshInstance3D and node.mesh != null:
        counts.meshes += 1
        counts.surfaces += node.mesh.get_surface_count()
    if node is Skeleton3D:
        counts.skeletons += 1
        counts.bones += node.get_bone_count()
    for child in node.get_children():
        inspect_node(child, counts)
