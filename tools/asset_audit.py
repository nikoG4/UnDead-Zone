#!/usr/bin/env python3
"""Read-only inventory of existing game data. Outputs metadata, not assets."""
import argparse
import collections
import gzip
import json
from pathlib import Path
import xml.etree.ElementTree as ET
import zipfile

LIMIT = 64 * 1024 * 1024

def audit(root):
    counts = collections.Counter()
    roots = collections.Counter()
    archive_entries = 0
    errors = []
    examples = {}
    for p in sorted(root.rglob("*")):
        if not p.is_file() or p.is_symlink():
            continue
        rel = p.relative_to(root).as_posix()
        kind = "".join(p.suffixes[-2:]).lower() if p.suffix.lower() == ".gz" else p.suffix.lower()
        counts[kind] += 1
        examples.setdefault(kind, rel)
        try:
            if p.suffix.lower() == ".gz":
                with gzip.open(p, "rb") as stream:
                    data = stream.read(LIMIT + 1)
                if len(data) > LIMIT:
                    raise ValueError("decompressed size exceeds audit limit")
                if kind in (".dae.gz", ".xml.gz"):
                    tag = ET.fromstring(data).tag.rsplit("}", 1)[-1]
                    roots[f"{kind}:{tag}"] += 1
                    if kind == ".dae.gz" and tag != "COLLADA":
                        raise ValueError("not a COLLADA document")
            elif p.suffix.lower() == ".zip":
                with zipfile.ZipFile(p) as archive:
                    archive_entries += len(archive.infolist())
        except (OSError, EOFError, ValueError, ET.ParseError, zipfile.BadZipFile) as exc:
            errors.append({"path": rel, "error": str(exc)})
    return {"files": sum(counts.values()), "extensions": dict(sorted(counts.items())),
            "xml_roots": dict(sorted(roots.items())), "zip_entries": archive_entries,
            "examples": examples, "errors": errors}

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=Path("static/game/data"))
    parser.add_argument("--output", type=Path, default=Path("asset-audit.json"))
    args = parser.parse_args()
    if not args.root.is_dir():
        parser.error("game data directory missing")
    report = audit(args.root)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(f"Files: {report['files']}; validation errors: {len(report['errors'])}")
    if not report["extensions"].get(".dae.gz") or not report["extensions"].get(".xml.gz"):
        return 2
    return int(bool(report["errors"]))

if __name__ == "__main__":
    raise SystemExit(main())
