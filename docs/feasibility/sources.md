# Sources

All dates are the day I read or ran the source: **2026-11-28**. "Repo" means this worktree (single "Initial commit" `16f4dbc`, no submodules).

## Read in this worktree
- `CLAUDE.md`, `LICENSE`, `NOTICE`, `Makefile`, `server/Dockerfile`, `server/amxx-xash.patch`, `server/defaults/**`
- `licenses/valve-hl1-sdk/LICENSE`, `game/cs16-client/LICENSE`, `game/cs16-client/3rdparty/ReGameDLL_CS/{LICENSE,LICENSE-TRANSITION.md}`, `.../regamedll/extra/cssdk/LICENSE` (title only)
- `game/engine/wscript`, `game/engine/engine/wscript`, header of `game/engine/engine/common/host.c`; `host.c:195` (`sys_ticrate` 100), `Host_Autosleep`; `net_ws.c` (Emscripten branches, thread creation macros, `wsport` cvar); `game/engine/{filesystem,ref/gl}/wscript` (`SIDE_MODULE`); `common/defaults.h:102` (`XASH_STATIC_LIBS`); `scripts/prepare-runtime.mjs` (precompile hook)
- `game/cs16-client/CMakeLists.txt:41-46` (Emscripten side-module settings); `ReGameDLL_CS/regamedll/public/tier0/platform.h`, `game_shared/counter.h`
- **Read by a subagent survey, not re-read line by line by me** (marked "via survey" in the reports): `game/client/Dockerfile` details, `game/engine/engine/platform/platform.h` inline asm, `lib_posix.c`, `sys_posix.c`, `sv_game.c`, ReGameDLL CMake SSE flags. Re-checked by grep at the end and confirmed: engine inline asm only in `platform.h`, ReGameDLL SSE flag condition, `CLOCK_MONOTONIC`/`usleep` in `sys_posix.c`, `net_websocket.c` = 307 lines, `SIDE_MODULE` in the filesystem and GL wscripts, `sys_ticrate` default 100. Not re-checked: `lib_posix.c`/`sv_game.c` details.

## Upstream, public unauthenticated reads
- https://api.github.com/repos/ludufre/metamod-p ; `.../releases/tags/v1.21p37-xash3d-git2` (asset sha256 digests equal the Dockerfile pins; fork of `mittorn/metamod-p`)
- https://api.github.com/repos/ludufre/amxmodx ; `.../releases/tags/v1.9.0-git5302-xash-git2` (digests equal the pins; fork of `Czarintax/amxmodx`)
- `git clone --depth 1 --branch xash3d-fix https://github.com/ludufre/metamod-p.git` -> HEAD `31758f38266bf6ba5e39c0860f914d1bb44a6108`, dated 2026-01-23 23:04 -0300
- `git clone --depth 1 --branch v1.9.0-git5302-xash-git2 https://github.com/ludufre/amxmodx.git` (+ `git submodule update --init --depth 1`, amtl `bee3fc51`) -> HEAD `165f205f42f87320d2a0f8137ef92b9d82b192d3` (equals the Dockerfile's assertion); `alliedmodders/hlsdk` @ `a0edb779` and `alliedmodders/metamod-hl1` @ `18a10db6` (the Dockerfile pins); read `hlsdk/LICENSE` (title), `metamod-hl1/GPL.txt` and its source header
- https://raw.githubusercontent.com/ludufre/metamod-p/xash3d-fix/metamod/metamod.cpp (GPL-2 header with HL linking exception), `/GPL.txt` listed in tree; `metamod/{Makefile,Config.mak,osdep.h,osdep_linkent_linux.cpp,engineinfo.cpp,osdep_detect_gamedll_linux.cpp}`
- https://raw.githubusercontent.com/ludufre/amxmodx/master/amxmodx/amxmodx.cpp (GPLv3-or-later header with "additional exceptions"); `amxmodx/AMBuilder` (JIT, ASM32, NASM sources); `AMBuildScript` (`-m32`); `modules/` and `third_party/` directory listings
- The three hash-pinned release tarballs (downloaded, sha256 verified, extracted into separate empty directories, inspected with `tar -t`, `file`, `readelf -d`, `nm -D` only): `metamod-1.21p37-xash3d-git2-linux.tar.gz`, `amxmodx-1.9.0-git5302-xash-git2-base-linux-gcc.tar.gz`, `amxmodx-1.9.0-git5302-xash-git2-cstrike-linux-gcc.tar.gz`
- https://developers.cloudflare.com/workers/platform/limits/index.md (128 MB per isolate including wasm, 64 MiB Worker size, 1 s startup, CPU 10 ms free / 30 s default, up to 5 min paid)
- https://developers.cloudflare.com/durable-objects/platform/limits/index.md (page `dateModified` 2026-11-13: 30 s CPU per request or WebSocket message, up to 5 min; WebSocket message size 32 MiB received)
- https://developers.cloudflare.com/workers/runtime-apis/web-standards/index.md (`eval`, `new Function`, `WebAssembly.compile`, `compileStreaming`, `instantiate(buffer)`, `instantiateStreaming` not allowed; `Date.now()` returns the time of the last I/O)
- https://developers.cloudflare.com/workers/runtime-apis/webassembly/index.md (`instantiate` only supports pre-compiled modules; SIMD supported; threading not possible; WASI experimental)
- https://developers.cloudflare.com/workers/runtime-apis/tcp-sockets/index.md (outbound `connect()` TCP; no UDP mention found)
- https://developers.cloudflare.com/workers/runtime-apis/websockets/index.md (inbound WebSocketPair)
- https://emscripten.org/docs/porting/asyncify.html (Asyncify and JSPI, `emscripten_sleep` example), https://emscripten.org/docs/porting/networking.html (read in full: WebSockets API, emulated TCP over WebSockets, `-sNODERAWSOCKETS` for Node, POSIX-sockets proxy; quote "direct access to TCP sockets is not possible from web browsers") and https://emscripten.org/docs/compiling/Dynamic-Linking.html (headings only). **The docs site identifies itself as `7.0.2-git (dev) documentation`; the pinned toolchain is 4.0.23, so doc claims were checked against the installed 4.0.23 `settings.js` where noted.**
- https://raw.githubusercontent.com/WebAssembly/wasi-sdk/main/README.md (threads experimental; dynamic linking "supported but not as fully baked as static linking"; C++ exceptions and setjmp need configuration), https://raw.githubusercontent.com/WebAssembly/wasi-libc/main/README.md (pthreads via wasi-threads), https://raw.githubusercontent.com/WebAssembly/wasi-sockets/main/README.md (Phase 3; TCP and UDP), https://raw.githubusercontent.com/WebAssembly/WASI/main/specifications/wasi-0.2.12/Overview.md (lists `wasi:sockets@0.2.12`), https://docs.wasmtime.dev/stability-tiers.html (lists the `wasi-sockets` proposal; `wasi-threads` as "unstable proposal"; flattened text, tier row not extracted), https://raw.githubusercontent.com/bytecodealliance/wasmtime/main/README.md. I could not locate the WASI preview1 socket function list (two paths returned 404) and make no claim about it.

## Run locally
- `docker build` of `server/Dockerfile` (image `csjs-feasibility-server:base`), wrapper `experiments/strace-server/Dockerfile`, runs under `strace -f -c` and `strace -f -e trace=file,network,process`, a plain run, and an engine + ReGameDLL-only run; probes sent to 127.0.0.1 only. Game data mounted read-only from the user's existing directory; never copied.
- `emscripten/emsdk:4.0.23` (`emcc` 4.0.23, Node v22.16.0 inside the image) for the six compile/link experiments under `experiments/`; its `src/settings.js` and `tools/link.py` were read for `NODERAWSOCKETS` (absent), `JSPI`, `STANDALONE_WASM`, `PURE_WASI`, `NODERAWFS`.
- Host Node v24.22.3 (`require('dgram')` present).

## Not consulted (listed so nobody assumes otherwise)
ReHLDS / Metamod-R repos, wasmtime runtime behavior (not installed; only the docs above), R2 limits, Durable Object alarm/timer docs, upstream Xash3D FWGS repo, licenses of libmaxminddb and libwebsockets.
