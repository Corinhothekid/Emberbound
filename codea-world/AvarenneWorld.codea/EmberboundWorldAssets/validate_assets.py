"""Audit the delivered Emberbound asset references. Uses Python stdlib only."""
from pathlib import Path
import hashlib
import json
import sys

ROOT = Path(__file__).resolve().parent

def read(name):
    return json.loads((ROOT / name).read_text(encoding="utf-8"))

def png_paths(node):
    if isinstance(node, dict):
        for key, value in node.items():
            if key == "path" and isinstance(value, str) and value.lower().endswith(".png"):
                yield value
            yield from png_paths(value)
    elif isinstance(node, list):
        for value in node:
            yield from png_paths(value)

def local(name):
    p = (ROOT / name).resolve()
    if not p.is_relative_to(ROOT):
        raise ValueError(f"Path escapes asset root: {name}")
    return p

def main():
    world = read("AssetManifest.json")
    motion = read("CadetAnimationManifest.json")
    queue = read("CadetMotionQueue.json")
    originals = read("cadets.json")
    world_paths = set(png_paths(world))
    motion_paths = {a["path"] for a in motion["assets"]}
    appearance_paths = {a["path"] for a in originals["records"]}
    queue_paths = {a["sourceArt"] for a in queue["appearances"]}
    expected = world_paths | motion_paths | appearance_paths | queue_paths | {"avarenne_base.png", "world_map.json", "Realm_Asset_Palettes.json"}
    errors = [f"Missing: {name}" for name in sorted(expected) if not local(name).is_file()]
    for asset in motion["assets"]:
        p = local(asset["path"])
        if p.is_file():
            digest = hashlib.sha256(p.read_bytes()).hexdigest()
            if digest != asset["sha256"]:
                errors.append(f"Motion SHA-256 mismatch: {asset['path']}")
    for name in sorted(expected):
        if name.endswith(".png") and local(name).is_file():
            with local(name).open("rb") as f:
                if f.read(8) != b"\x89PNG\r\n\x1a\n":
                    errors.append(f"Invalid PNG signature: {name}")
    print(f"World manifest PNG references: {len(world_paths)}")
    print(f"Motion sprite PNGs: {len(motion_paths)}")
    print(f"Original appearance PNGs: {len(appearance_paths)}")
    print(f"Unique referenced files: {len(expected)}")
    for error in errors:
        print(error, file=sys.stderr)
    print("PASS: asset references and motion checksums" if not errors else f"FAIL: {len(errors)} checks")
    return int(bool(errors))

if __name__ == "__main__":
    raise SystemExit(main())
