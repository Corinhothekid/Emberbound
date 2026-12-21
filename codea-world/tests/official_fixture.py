"""Translate the supplied JSON to Lua for the headless Codea API fixture."""

import json
import sys
from pathlib import Path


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


root = Path("AvarenneWorld.codea/OfficialData")
documents = {path.name: json.loads(path.read_text(encoding="utf-8-sig")) for path in root.glob("*.json")}
Path(sys.argv[1]).write_text("return " + lua(documents), encoding="utf-8")
