#!/usr/bin/env sh
# Runs CI's checks locally: luacheck, a Lua 5.1 parse of every TOC file, the three lints, and the specs.
# LUAC51 may name a luac5.1 binary; without it the parse falls back to LuaJIT's compiler.
# BUSTED may name a busted binary; without it the specs run on tools/spec_runner.lua.
set -e
cd "$(dirname "$0")/.."

${LUACHECK:-luacheck} --quiet .
for file in $(grep -v '^#' Lightwell/Lightwell.toc | tr -d '\r' | grep '\.lua$'); do
  if [ -n "$LUAC51" ]; then "$LUAC51" -p "Lightwell/$file"; else luajit -e "assert(loadfile('Lightwell/$file'))"; fi
done
luajit tools/mouse_lint.lua Lightwell
luajit tools/api_lint.lua Lightwell
luajit tools/kit_lint.lua Lightwell
if [ -n "$BUSTED" ]; then "$BUSTED"; else luajit tools/spec_runner.lua; fi
echo "check.sh: all checks passed"
