#!/usr/bin/env bash
# Usage: run.sh <mode> <outdir> [seconds]
#   mode = count  -> strace -f -c            (syscall counts)
#   mode = inv    -> strace -f -e trace=...  (file/network/process inventory)
#   mode = plain  -> no strace               (memory measurement via /proc)
# GAME_DATA must point at the user's own game data; it is mounted read-only
# and is never copied. Ports are bound to 127.0.0.1 only.
set -euo pipefail
mode=${1:?mode}; out=${2:?outdir}; secs=${3:-45}
GAME_DATA=${GAME_DATA:?set GAME_DATA to the game-data directory}
mkdir -p "$out"; chmod 777 "$out"
name=csjs-feas-$mode
IMG=csjs-feasibility-server:strace
args=(+hostname CSJS +maxplayers 16 +map de_dust2)
case $mode in
  count) pre=(strace -f -c -o /trace/count.txt) ;;
  inv)   pre=(strace -f -s 96 -e trace=file,network,process -o /trace/inv.txt) ;;
  plain) pre=() ;;
esac
docker rm -f "$name" >/dev/null 2>&1 || true
# stdin stays open so the engine's -console does not see EOF
( sleep "$secs"; echo quit ) | docker run -i --rm --name "$name" --platform linux/amd64 \
  --cap-add SYS_PTRACE \
  -p 127.0.0.1:27016:27016/tcp -p 127.0.0.1:27015:27015/udp \
  --mount type=bind,src="$GAME_DATA",dst=/data,readonly \
  --mount type=bind,src="$(realpath "$out")",dst=/trace \
  --entrypoint "${pre[0]:-/csjs/xash}" "$IMG" \
  "${pre[@]:1}" $( [ ${#pre[@]} -gt 0 ] && echo /csjs/xash ) \
  -game cstrike -rodir /data -dll /csjs/cstrike/addons/metamod/dlls/metamod.so -console \
  "${args[@]}" > "$out/console-$mode.txt" 2>&1
