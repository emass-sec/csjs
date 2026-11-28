#!/usr/bin/env bash
# Question: is the server code (sv_*.c, game DLL loader) linked into the browser/client wasm engine, i.e. does the
# client build already contain what a listen server needs? Builds the engine exactly as game/client/Dockerfile's
# wasm-engine stage does (compile/link only, nothing is run) and searches the resulting wasm for server-side strings.
# Usage: run.sh <outdir>
set -uo pipefail
REPO=$(cd "$(dirname "$0")/../../../.." && pwd)
OUT=${1:?output dir}; mkdir -p "$OUT"; rm -rf "$OUT/src"; cp -r "$REPO/game/engine" "$OUT/src"
docker run --rm --user "$(id -u):$(id -g)" -e HOME=/tmp -e EM_CACHE=/work/emcache -e EMCC_CFLAGS="-s USE_SDL=2" -v "$OUT":/work emscripten/emsdk:4.0.23 bash -c '
  cd /work/src && CFLAGS=-fPIC CXXFLAGS=-fPIC CC=emcc CXX=em++ ./waf configure --emscripten -T release 2>&1 | tail -3
  emmake ./waf build -j4 2>&1 | tail -4
  ls -la build/engine/xash.wasm
  for s in "Server Edicts Zone" "SV_LoadProgs" "GetEntityAPI" "GiveFnptrsToDll" "sv_maxclients" "maxplayers" "changelevel" "listen"; do printf "%-22s occurrences in xash.wasm: " "$s"; grep -a -c -F "$s" build/engine/xash.wasm; done'
