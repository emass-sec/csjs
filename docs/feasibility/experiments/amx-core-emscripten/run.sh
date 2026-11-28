#!/usr/bin/env bash
# Question: does the AMX Mod X scripting VM (amx.cpp, the Pawn interpreter) compile under Emscripten
# in interpreter-only mode (no JIT, no ASM32, no NASM files)? Compile-only; source cloned separately and mounted read-only.
# The AMXX headers need the HL SDK and Metamod headers: the same alliedmodders/hlsdk and alliedmodders/metamod-hl1 commits the Dockerfile pins.
# Usage: run.sh <ludufre/amxmodx checkout at tag v1.9.0-git5302-xash-git2, with submodules> <alliedmodders/hlsdk @ a0edb779> <alliedmodders/metamod-hl1 @ 18a10db6>
set -uo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
SRC=$(realpath "${1:?amxmodx checkout}"); HL=$(realpath "${2:?hlsdk checkout}"); MM=$(realpath "${3:?metamod-hl1 checkout}")
docker run --rm --user "$(id -u):$(id -g)" -e HOME=/tmp -e EM_CACHE=/tmp/emcache -v "$HERE":/h:ro -v "$SRC":/src:ro -v "$HL":/hl:ro -v "$MM":/mm:ro emscripten/emsdk:4.0.23 bash -c '
  cd /src/amxmodx; mkdir -p /tmp/o
  for f in amx amxcore amxdbg amxxfile; do
    if em++ -c -O2 -fPIC -w -fpermissive -std=gnu++14 -DHAVE_STDINT_H -DLINUX -Dlinux=1 -D__linux=1 -D__linux__ -I. -I../public -I../public/amtl -I../third_party -I../third_party/hashing -I../third_party/utf8rewind -I../third_party/parson -I../third_party/zlib -I../third_party/libmaxminddb/include -I/hl/dlls -I/hl/engine -I/hl/common -I/hl/pm_shared -I/hl/public -I/mm/metamod $f.cpp -o /tmp/o/$f.o 2>/tmp/o/$f.err; then echo "OK   $f.cpp ($(stat -c %s /tmp/o/$f.o) bytes)"; else echo "FAIL $f.cpp"; grep -E "error" /tmp/o/$f.err | head -4 | cut -c1-200; fi
  done
  echo "--- link + run under Node"
  em++ -O2 -w -fpermissive -std=gnu++14 -DHAVE_STDINT_H -DLINUX -Dlinux=1 -D__linux=1 -D__linux__ -I. -I../public -I../public/amtl -I../third_party -I../third_party/hashing -I../third_party/utf8rewind -I../third_party/parson -I../third_party/zlib -I/hl/dlls -I/hl/engine -I/hl/common -I/hl/pm_shared -I/hl/public -I/mm/metamod /h/harness.cpp /tmp/o/amx.o /tmp/o/amxcore.o /tmp/o/amxdbg.o /tmp/o/amxxfile.o -sUSE_ZLIB=1 -sENVIRONMENT=node -o /tmp/o/amxcore.js 2>&1 | grep -E "error|undefined" | head -10
  node /tmp/o/amxcore.js; echo "node exit=$?"; ls -la /tmp/o/amxcore.wasm | awk "{print \$5, \$9}"'
