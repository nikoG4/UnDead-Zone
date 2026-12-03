"""Blender 3.6 CLI: validate one compressed COLLADA model and export locally.
Run: blender -b --python-exit-code 1 --python tools/model_probe.py -- INPUT OUTPUT REPORT
Do not publish the generated GLB; only the metadata report is suitable for CI.
"""
import bpy
import gzip
import json
import sys
import tempfile
from pathlib import Path

def main():
    source, output, report = map(Path, sys.argv[sys.argv.index("--")+1:])
    source, output, report = source.resolve(), output.resolve(), report.resolve()
    output.parent.mkdir(parents=True, exist_ok=True)
    report.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    # Keep the DAE beside its original textures so relative references resolve.
    with tempfile.NamedTemporaryFile(suffix=".dae", dir=source.parent, delete=False) as tmp:
        dae = Path(tmp.name)
        try:
            with gzip.open(source, "rb") as stream:
                data = stream.read(64 * 1024 * 1024 + 1)
            if len(data) > 64 * 1024 * 1024:
                raise ValueError("Model exceeds decompression limit")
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
                        "meshes": len(meshes), "vertices": vertices,
                        "armatures": sum(o.type == "ARMATURE" for o in bpy.context.scene.objects),
                        "materials": len(bpy.data.materials),
                        "images": len(bpy.data.images),
                        "missing_images": [i.name for i in bpy.data.images if i.source == "FILE" and not i.packed_file and not Path(bpy.path.abspath(i.filepath)).is_file()]}
            result = bpy.ops.export_scene.gltf(filepath=str(output), export_format="GLB")
            if "FINISHED" not in result or not output.is_file():
                raise RuntimeError("GLB export failed")
            # Reimport to verify the exported file actually contains geometry.
            bpy.ops.wm.read_factory_settings(use_empty=True)
            bpy.ops.import_scene.gltf(filepath=str(output))
            metadata["roundtrip_vertices"] = sum(len(o.data.vertices) for o in bpy.context.scene.objects if o.type == "MESH")
            if not metadata["roundtrip_vertices"]:
                raise RuntimeError("GLB roundtrip contains no geometry")
            report.write_text(json.dumps(metadata, indent=2) + "\n")
            print(json.dumps(metadata))
        finally:
            dae.unlink(missing_ok=True)

if __name__ == "__main__":
    main()
