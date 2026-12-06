"""Read-only local COLLADA reference audit; never copies or exports assets."""
import argparse
import gzip
import json
from pathlib import Path
from urllib.parse import unquote, urlsplit
import xml.etree.ElementTree as ET
import tempfile

LIMIT = 64 * 1024 * 1024

def audit(root, source, index):
    with gzip.open(source, "rb") as stream:
        data = stream.read(LIMIT + 1)
    if len(data) > LIMIT:
        raise ValueError("decompression limit")
    xml = ET.fromstring(data)
    refs = []
    external_matches = []
    for image in xml.findall(".//{*}library_images/{*}image"):
        for node in image.findall("{*}init_from"):
            value = (node.text or "").strip()
            if not value:
                continue
            path = unquote(value).replace("\\", "/")
            url = urlsplit(path)
            name = url.path.rsplit("/", 1)[-1].casefold()
            candidates = index.get(name, [])
            direct = (source.parent / path).resolve()
            if url.scheme or path.startswith("/"):
                status = "external"
                external_matches.append("unique" if len(candidates) == 1 else "ambiguous" if candidates else "missing")
            elif direct.is_relative_to(root) and direct.is_file():
                status = "relative"
            elif len(candidates) == 1:
                status = "unique_basename"
            elif candidates:
                status = "ambiguous"
            else:
                status = "missing"
            refs.append(status)
    return {"source": source.name, "references": len(refs),
            "counts": {s: refs.count(s) for s in sorted(set(refs))},
            "external_local_candidates": {s: external_matches.count(s) for s in sorted(set(external_matches))}}

def build_index(root):
    index = {}
    for p in root.rglob("*"):
        if p.is_file() and p.resolve().is_relative_to(root):
            index.setdefault(p.name.casefold(), []).append(p)
    return index

def self_test():
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp).resolve()
        (root / "a").mkdir()
        (root / "b").mkdir()
        for name in ("a/local.png", "b/unique.png", "a/dup.png", "b/dup.png"):
            (root / name).touch()
        source = root / "a/model.dae.gz"
        refs = ["local.png", "old/unique.png", "old/dup.png", "absent.png", "https://example.invalid/a.png", "file:///old/unique.png", "C:/old/dup.png"]
        xml = "<COLLADA><library_images>" + "".join("<image><init_from>"+x+"</init_from></image>" for x in refs) + "</library_images></COLLADA>"
        with gzip.open(source, "wb") as f:
            f.write(xml.encode())
        result = audit(root, source, build_index(root))
        assert result["counts"] == {"relative": 1, "unique_basename": 1, "ambiguous": 1, "missing": 1, "external": 3}, result
        assert result["external_local_candidates"] == {"unique": 1, "ambiguous": 1, "missing": 1}, result
    print("TEXTURE_AUDIT_SELF_TEST_PASS")

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--root", type=Path)
    p.add_argument("--self-test", action="store_true")
    p.add_argument("models", nargs="*", type=Path)
    args = p.parse_args()
    if args.self_test:
        self_test()
    if args.models:
        if not args.root:
            p.error("--root required")
        root = args.root.resolve()
        index = build_index(root)
        for model in args.models:
            source = model.resolve()
            if not source.is_relative_to(root):
                p.error("model outside root")
            print(json.dumps(audit(root, source, index)))
if __name__ == "__main__":
    main()
