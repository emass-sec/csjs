#!/usr/bin/env bash
# Question: does the vendored Xash3D engine configure and build as a *dedicated* server under Emscripten
# (no SDL, no GL, no libwebsockets)? Compile/link test only; nothing is run.
# Usage: run.sh <outdir> [extra waf configure args]
set -uo pipefail
REPO=$(cd "$(dirname "$0")/../../../.." && pwd)
OUT=${1:?output dir}; shift; mkdir -p "$OUT"
rm -rf "$OUT/src"; cp -r "$REPO/game/engine" "$OUT/src"   # waf writes its build dir into the tree
docker run --rm --user "$(id -u):$(id -g)" -e HOME=/tmp -e EM_CACHE=/work/emcache -v "$OUT":/work \
  emscripten/emsdk:4.0.23 bash -c '
    cd /work/src
    export CFLAGS=-fPIC CXXFLAGS=-fPIC CC=emcc CXX=em++
    echo "=== configure"; ./waf configure --emscripten -T release --dedicated '"$*"' 2>&1 | tail -40
    echo "=== build";     emmake ./waf build -j4 -k 2>&1 | tail -60
  ' | tee "$OUT/log.txt"
