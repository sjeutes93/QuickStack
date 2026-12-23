#!/bin/sh
# Runs the QuickStack tests against a mock of the WoW API. Needs texlua or Lua 5.3+.
cd "$(dirname "$0")" || exit 1
LUA=$(command -v lua5.4 || command -v lua || command -v texlua)
for t in t1 t2 t3; do "$LUA" ./$t.lua || exit 1; done
