#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
lua_bin=${LUA:-}
if [ -z "$lua_bin" ]; then
    for name in lua5.4 lua5.3 texlua lua; do
        if command -v "$name" >/dev/null 2>&1; then
            lua_bin=$name
            break
        fi
    done
fi
if [ -z "$lua_bin" ]; then
    printf '%s\n' 'Install Lua 5.3+ or set LUA to the path of an interpreter.' >&2
    exit 1
fi
fixture="$(mktemp)"
trap 'rm -f "$fixture"' EXIT
python3 tests/official_fixture.py "$fixture" "$@"
for test in assets world_model render; do
    "$lua_bin" "tests/$test.lua"
done
"$lua_bin" tests/startup.lua "$fixture"
"$lua_bin" tests/viewer.lua "$fixture"
