"""Blender 3.6 CLI: validate one compressed COLLADA model and export locally.
Run: blender -b --python-exit-code 1 --python tools/model_probe.py -- INPUT OUTPUT REPORT
Do not publish the generated GLB; only the metadata report is suitable for CI.
"""
import bpy
import json
import sys
import tempfile
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
from texture_audit import relink, build_index

def main():
    source, output, report = map(Path, sys.argv[sys.argv.index("--")+1:])
    source, output, report = source.resolve(), output.resolve(), report.resolve()
    output.parent.mkdir(parents=True, exist_ok=True)
    report.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    # Resolve only within the model tree; stage outside the original assets.
    root = next((p for p in source.parents if p.name == "models"), source.parent)
    with tempfile.NamedTemporaryFile(suffix=".dae", delete=False) as tmp:
        dae = Path(tmp.name)
        try:
            data, texture_counts = relink(root, source, build_index(root))
            tmp.write(data)
            tmp.close()
            result = bpy.ops.wm.collada_import(filepath=str(dae))
            if "FINISHED" not in result:
                raise RuntimeError("COLLADA import failed")
            meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
            vertices = sum(len(o.data.vertices) for o in meshes)
            if not vertices:
                raise RuntimeError("No mesh vertices imported")
            metadata = {"source": source.name, "blender": bpy.app.version_string,
                        "texture_relink": texture_counts, "meshes": len(meshes), "vertices": vertices,
                        "armatures": sum(o.type == "ARMATURE" for o in bpy.context.scene.objects),
                        "materials": len(bpy.data.materials),
                        "images": len(bpy.data.images),
                        "missing_images": [i.name for i in bpy.data.images if i.source == "FILE" and not i.packed_file and not Path(bpy.path.abspath(i.filepath)).is_file()]}
            # Count actual polygon assignments, including empty material slots.
            usage = {m.name: 0 for m in bpy.data.materials}
            unassigned = 0
            for obj in meshes:
                slots = obj.material_slots
                for polygon in obj.data.polygons:
                    index = polygon.material_index
                    material = slots[index].material if index < len(slots) else None
                    if material is None:
                        unassigned += 1
                    else:
                        usage[material.name] += 1
            metadata["material_polygon_counts"] = sorted(usage.values())
            metadata["unused_materials"] = sum(count == 0 for count in usage.values())
            metadata["unassigned_polygons"] = unassigned
            metadata["material_graphs"] = [{"nodes": sorted(n.type for n in m.node_tree.nodes), "links": sorted([l.from_node.type, l.from_socket.name, l.to_node.type, l.to_socket.name] for l in m.node_tree.links)} for m in bpy.data.materials if m.use_nodes and m.node_tree]
            # COLLADA may create lazy image datablocks. Force decoding before export.
            # Do not load anything outside the authorized model tree.
            decode = []
            for image in bpy.data.images:
                if image.source != "FILE":
                    continue
                candidate = Path(bpy.path.abspath(image.filepath)).resolve()
                entry = {"suffix": candidate.suffix.lower(), "status": "blocked"}
                if candidate.is_relative_to(root) and candidate.is_file():
                    try:
                        image.reload()
                        width, height = image.size
                        if width and height and len(image.pixels):
                            image.pack()
                            entry.update(status="decoded", width=width, height=height)
                        else:
                            entry["status"] = "empty"
                    except (RuntimeError, ValueError, OSError):
                        entry["status"] = "decode_error"
                decode.append(entry)
            metadata["image_decode"] = decode
            metadata["decoded_images"] = sum(e["status"] == "decoded" for e in decode)
            result = bpy.ops.export_scene.gltf(filepath=str(output), export_format="GLB")
            if "FINISHED" not in result or not output.is_file():
                raise RuntimeError("GLB export failed")
            # Reimport to verify the exported file actually contains geometry.
            bpy.ops.wm.read_factory_settings(use_empty=True)
            bpy.ops.import_scene.gltf(filepath=str(output))
            metadata["roundtrip_vertices"] = sum(len(o.data.vertices) for o in bpy.context.scene.objects if o.type == "MESH")
            metadata["roundtrip_loaded_images"] = sum(bool(i.size[0] and i.size[1] and len(i.pixels)) for i in bpy.data.images if i.source != "GENERATED")
            metadata["roundtrip_textured_materials"] = sum(bool(m.use_nodes and any(n.type == "TEX_IMAGE" and n.image and n.image.has_data for n in m.node_tree.nodes)) for m in bpy.data.materials)
            if not metadata["roundtrip_vertices"]:
                raise RuntimeError("GLB roundtrip contains no geometry")
            metadata["texture_roundtrip_pass"] = (texture_counts["resolved"] == 0 or (metadata["roundtrip_loaded_images"] >= metadata["decoded_images"] > 0 and metadata["decoded_images"] == texture_counts["resolved"] and metadata["roundtrip_textured_materials"] > 0))
            if not metadata["texture_roundtrip_pass"]:
                print("TEXTURE_ROUNDTRIP_FAIL: resolved references did not survive GLB export")
            report.write_text(json.dumps(metadata, indent=2) + "\n")
            print(json.dumps(metadata))
        finally:
            dae.unlink(missing_ok=True)

if __name__ == "__main__":
    main()
