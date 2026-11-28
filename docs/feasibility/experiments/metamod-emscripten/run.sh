#!/usr/bin/env bash
# Question: do the Metamod-P (ludufre/metamod-p, branch xash3d-fix) sources compile under Emscripten?
# Source is cloned separately (public repo, commit recorded in README) and mounted read-only. Compile-only: each .cpp -> .o.
# Usage: run.sh <path to metamod-p checkout>
set -uo pipefail
SRC=$(realpath "${1:?metamod-p checkout}")
docker run --rm --user "$(id -u):$(id -g)" -e HOME=/tmp -e EM_CACHE=/tmp/emcache -v "$SRC":/src:ro emscripten/emsdk:4.0.23 bash -c '
  cd /src/metamod; mkdir -p /tmp/o
  FILES="api_hook api_info commands_meta conf_meta dllapi engine_api engineinfo game_support game_autodetect h_export linkgame linkplug log_meta meta_eiface metamod mlist mplayer mplugin mqueue mreg mutil osdep osdep_p reg_support sdk_util studioapi support_meta thread_logparse vdate osdep_linkent_linux osdep_detect_gamedll_linux"
  ok=0; bad=0
  for f in $FILES; do
    if em++ -c -fPIC -w -fpermissive -D__METAMOD_BUILD__ -Dlinux=1 -D__linux__ -DXASH_DLSYM_META -I. -I../hlsdk/common -I../hlsdk/dlls -I../hlsdk/engine -I../hlsdk/pm_shared $f.cpp -o /tmp/o/$f.o 2>/tmp/o/$f.err; then ok=$((ok+1)); else bad=$((bad+1)); echo "FAIL $f: $(grep -m1 -E "error" /tmp/o/$f.err | cut -c1-220)"; fi
  done
  echo "compiled OK: $ok  failed: $bad"
'
