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

def relink(root, source, index):
    """Return temporary COLLADA bytes and counts; never fetch network URLs."""
    with gzip.open(source, "rb") as stream:
        data = stream.read(LIMIT + 1)
    if len(data) > LIMIT:
        raise ValueError("decompression limit")
    if b"<!DOCTYPE" in data.upper() or b"<!ENTITY" in data.upper():
        raise ValueError("DTD/entity declarations not supported")
    xml = ET.fromstring(data)
    counts = {"resolved": 0, "unresolved": 0}
    for node in xml.findall(".//{*}library_images/{*}image/{*}init_from"):
        path = unquote((node.text or "").strip()).replace(chr(92), "/")
        url = urlsplit(path)
        local = not url.scheme or url.scheme == "file" or (len(url.scheme) == 1 and path[1:2] == ":")
        direct = (source.parent / path).resolve() if not url.scheme else None
        candidates = index.get(url.path.rsplit("/", 1)[-1].casefold(), [])
        chosen = None
        if local and direct and direct.is_relative_to(root) and direct.is_file():
            chosen = direct
        elif local and len(candidates) == 1:
            chosen = candidates[0].resolve()
        if chosen and chosen.is_relative_to(root) and chosen.is_file():
            node.text = chosen.as_uri()
            counts["resolved"] += 1
        else:
            # Fail closed: do not leave remote or ambiguous references usable.
            node.text = "urn:deadzone:unresolved-texture"
            counts["unresolved"] += 1
    return ET.tostring(xml, encoding="utf-8", xml_declaration=True), counts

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
        original = source.read_bytes()
        rewritten, counts = relink(root, source, build_index(root))
        assert counts == {"resolved": 3, "unresolved": 4}, counts
        nodes = ET.fromstring(rewritten).findall(".//{*}init_from")
        assert nodes[0].text == (root / "a/local.png").as_uri()
        assert nodes[4].text == "urn:deadzone:unresolved-texture"
        assert source.read_bytes() == original
    print("TEXTURE_RELINK_SELF_TEST_PASS")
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
