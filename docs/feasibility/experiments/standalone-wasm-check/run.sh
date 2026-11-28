#!/usr/bin/env bash
# Question: what does Emscripten's standalone (wasm-only) output import for POSIX sockets, and can it be combined with dynamic linking (dlopen)?
# Compile/link only; nothing is run. Uses the pinned emsdk image.
set -uo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
docker run --rm --user "$(id -u):$(id -g)" -e HOME=/tmp -e EM_CACHE=/tmp/emcache -v "$HERE":/h:ro emscripten/emsdk:4.0.23 bash -c '
  cd /tmp
  echo "== A: -sSTANDALONE_WASM (sockets only, no dlopen)"; sed "/dlfcn/d;/dlopen/d" /h/t_udp.c > a.c
  emcc a.c -O1 -sSTANDALONE_WASM -o a.wasm 2>&1 | head -5; node -e "
    WebAssembly.compile(require(\"fs\").readFileSync(\"a.wasm\")).then(m=>{const by={};for(const i of WebAssembly.Module.imports(m))(by[i.module]??=[]).push(i.name);for(const k in by)console.log(\" import module\",k,by[k].join(\" \"))})"
  echo "== B: -sSTANDALONE_WASM -sMAIN_MODULE=1 (with dlopen)"; emcc /h/t_udp.c -O1 -sSTANDALONE_WASM -sMAIN_MODULE=1 -o b.wasm 2>&1 | grep -v -E "^(cache|system_libs):INFO" | head -6; node -e "WebAssembly.compile(require(\"fs\").readFileSync(process.argv[1])).then(m=>{const by={};for(const i of WebAssembly.Module.imports(m))(by[i.module]??=[]).push(i.name);for(const k in by)console.log(\" import module\",k,by[k].length,by[k].filter(n=>/dl|dylink|syscall_(socket|bind|recv|send)|table|memory_base|GOT/i.test(n)).slice(0,14).join(\" \"))})" b.wasm
  echo "== C: -sMAIN_MODULE=1 without STANDALONE_WASM (the repo way)"; emcc /h/t_udp.c -O1 -sMAIN_MODULE=1 -sENVIRONMENT=node -o c.js 2>&1 | grep -v -E "^(cache|system_libs):INFO" | head -6; ls c.wasm 2>&1 | head -1'
