#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
lua_bin=${LUA:-}
if [ -z "$lua_bin" ]; then
    for candidate in lua5.4 lua5.3 lua texlua; do
        if command -v "$candidate" >/dev/null 2>&1; then
            lua_bin=$candidate
            break
        fi
    done
fi
if [ -z "$lua_bin" ]; then
    printf '%s\n' 'Install Lua 5.3+ or set LUA to its executable.' >&2
    exit 1
fi
for test_file in tests/*.lua; do
    "$lua_bin" "$test_file"
done
