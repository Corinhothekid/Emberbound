"""Translate the supplied JSON to Lua for the headless Codea API fixture."""

import json
import plistlib
import sys
from pathlib import Path
from zipfile import ZipFile


def lua(value):
    if isinstance(value, bool):
        return str(value).lower()
    if isinstance(value, str):
        return json.dumps(value, ensure_ascii=False)
    if isinstance(value, (int, float)):
        return repr(value)
    if isinstance(value, list):
        return "{" + ",".join(map(lua, value)) + "}"
    if isinstance(value, dict):
        fields = ("[" + lua(k) + "]=" + lua(v) for k, v in value.items() if v is not None)
        return "{" + ",".join(fields) + "}"
    return "nil"


project = Path("AvarenneWorld.codea")
root = project / "OfficialData"
documents = {path.name: json.loads(path.read_text(encoding="utf-8-sig")) for path in root.glob("*.json")}
tabs = plistlib.loads((project / "Info.plist").read_bytes())["Buffer Order"]
assert tabs[0] == "Main", "Codea must open the Main tab first"
assert len(tabs) == len(set(tabs)), "Info.plist contains duplicate tabs"
actual = {path.stem for path in project.glob("*.lua")}
assert set(tabs) == actual, f"Codea tab inventory mismatch: missing {actual-set(tabs)}, extraneous {set(tabs)-actual}"
if len(sys.argv) > 2:
    with ZipFile(sys.argv[2]) as archive:
        roots = [name[:-len("Info.plist")] for name in archive.namelist()
                 if name.endswith("/" + project.name + "/Info.plist") or name == f"{project.name}/Info.plist"]
        assert len(roots) == 1, "Archive must contain one Codea project"
        packed = roots[0]
        manifest = plistlib.loads(archive.read(packed + "Info.plist"))
        assert manifest["Buffer Order"] == tabs, "Archive tab order does not match the project"
        siblings = {name[len(packed):] for name in archive.namelist() if name.startswith(packed)}
        assert {Path(name).stem for name in siblings if name.endswith(".lua") and "/" not in name} == actual
        for tab in tabs:
            source = (project / f"{tab}.lua").read_bytes()
            assert archive.read(packed + tab + ".lua") == source, f"Archive contains obsolete {tab}.lua"
documents["__tabs"] = tabs
Path(sys.argv[1]).write_text("return " + lua(documents), encoding="utf-8")
