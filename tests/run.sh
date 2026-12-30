#!/bin/sh
# Runs the QuickStack tests against a mock of the WoW API.
# The game uses Lua 5.1, so that version is preferred; newer versions work too.
cd "$(dirname "$0")" || exit 1
LUA=${LUA:-$(command -v lua5.1 || command -v lua || command -v lua5.4 || command -v texlua)}
[ -n "$LUA" ] || { echo "No Lua interpreter found"; exit 1; }
for t in locales t1 t2 t3 t4; do "$LUA" ./$t.lua || exit 1; done
