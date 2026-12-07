"""Read-only GLB JSON audit; emits counts only, never asset data."""
import argparse
import json
import struct
from pathlib import Path

def audit(doc):
    materials = doc.get("materials", [])
    used = {p["material"] for m in doc.get("meshes", []) for p in m.get("primitives", []) if "material" in p}
    textures = doc.get("textures", [])
    images = doc.get("images", [])
    def image_for(m):
        t = m.get("pbrMetallicRoughness", {}).get("baseColorTexture")
        if t is None:
            return None
        return textures[t["index"]].get("source")
    refs = {i: image_for(m) for i, m in enumerate(materials)}
    return {"materials": len(materials), "used_materials": len(used),
            "unused_materials": len(materials)-len(used),
            "used_basecolor_materials": sum(refs[i] is not None for i in used),
            "distinct_used_basecolor_images": len({refs[i] for i in used if refs[i] is not None}),
            "images": len(images), "embedded_images": sum("bufferView" in i for i in images)}

def read_glb(path):
    with path.open("rb") as f:
        magic, version, total = struct.unpack("<4sII", f.read(12))
        length, kind = struct.unpack("<I4s", f.read(8))
        if magic != b"glTF" or version != 2 or kind != b"JSON" or total != path.stat().st_size or length > min(total-20, 64*1024*1024):
            raise ValueError("Invalid GLB header")
        return json.loads(f.read(length))

def self_test():
    d = {"materials": [{"pbrMetallicRoughness":{"baseColorTexture":{"index":i}}} for i in range(3)],
         "textures":[{"source":0},{"source":0},{"source":1}],
         "images":[{"bufferView":0},{"bufferView":1}],
         "meshes":[{"primitives":[{"material":0},{"material":1}]}]}
    assert audit(d) == {"materials":3,"used_materials":2,"unused_materials":1,"used_basecolor_materials":2,"distinct_used_basecolor_images":1,"images":2,"embedded_images":2}
    d["meshes"][0]["primitives"].append({"material":2})
    assert audit(d)["distinct_used_basecolor_images"] == 2
    assert audit({})["images"] == 0
    print("GLB_MATERIAL_AUDIT_SELF_TEST_PASS")

if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("glb", type=Path, nargs="?")
    p.add_argument("--self-test", action="store_true")
    a = p.parse_args()
    if a.self_test:
        self_test()
    elif a.glb:
        print(json.dumps(audit(read_glb(a.glb)), sort_keys=True))
    else:
        p.error("provide GLB or --self-test")
