#!/usr/bin/env bash
# Question: does ReGameDLL_CS (BUILD_SERVER=ON) compile and link as an Emscripten SIDE_MODULE?
# Builds a copy of the source and writes output to $OUT (outside the repo). Compile test only.
set -uo pipefail
REPO=$(cd "$(dirname "$0")/../../../.." && pwd)
OUT=${1:?output dir}; mkdir -p "$OUT"
# ReGameDLL's cmake runs appversion.sh, which writes a header into the source tree, so the tree must be writable.
# Work on a throwaway copy of the code (no game data is involved) instead of mounting the repo.
rm -rf "$OUT/src" "$OUT/build"; cp -r "$REPO/game/cs16-client" "$OUT/src"
docker run --rm --user "$(id -u):$(id -g)" -e HOME=/tmp -e EM_CACHE=/work/emcache \
  -v "$OUT":/work emscripten/emsdk:4.0.23 bash -c '
    emcmake cmake -S /work/src -B /work/build -G "Unix Makefiles" -DCMAKE_BUILD_TYPE=Release \
      -DBUILD_CLIENT=OFF -DBUILD_MAINUI=OFF -DBUILD_SERVER=ON -DBUILD_BOTS=OFF 2>&1 | tail -25
    echo "=== build (keep going on errors) ==="
    cmake --build /work/build --parallel 4 -- -k 2>&1 | tee /work/build.log | tail -60
    echo "=== artifacts ==="; find /work/build -name "*.wasm" -o -name "*.so" | head
  '
