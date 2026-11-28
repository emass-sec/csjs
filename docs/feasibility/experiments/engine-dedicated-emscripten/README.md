# engine-dedicated-emscripten

**Question:** does the vendored Xash3D engine build as a *dedicated* server under Emscripten (no SDL, GL or libwebsockets)?

**Command:** `./run.sh <outdir>` (copies `game/engine`, runs `./waf configure --emscripten -T release --dedicated` and `emmake ./waf build` in `emscripten/emsdk:4.0.23`). Run 2026-11-28. Nothing was executed.

**Result**
1. `configure` succeeded. Build: every task compiled except `engine/common/net_ws.c`, so the link step was not reached. `net_ws.c` failed to compile: the `#if XASH_EMSCRIPTEN` receive branch (`NET_QueuePacket`, line 1380) calls client-only functions (`CL_IsFromConnectingServer`, `CL_GetSplitSize`, `CL_HasActiveNetRequest`) that do not exist in a dedicated build. All Emscripten branches in `net_ws.c` (lines 25, 1380, 1546, 1702, 1898) are the browser client's `CSJS_BrowserNetReceive/Send` JS shim.
2. Throwaway patch 1: make those branches `#if XASH_EMSCRIPTEN && !XASH_DEDICATED` so the native socket code is used. Compiles.
3. Link then failed with **3 distinct undefined symbols** (`cl`, `clgame`, `gl_vsync`), all from the `XASH_EMSCRIPTEN` blocks in `engine/common/host.c` (client frame loop code, lines 24, 113, 179, 814, 1460, 1496).
4. Throwaway patch 2: same `&& !XASH_DEDICATED` guard in `host.c`. **The dedicated engine linked**: `xash.wasm` 0.99 MB, 46 imports (including `__syscall_socket`, `__syscall_bind`, `__syscall_sendto`, `__syscall_recvfrom`, `_poll_js`, `clock_time_get`), 21 exports. The link used the repo's web-oriented flags unchanged (`MAIN_MODULE=1`, `ENVIRONMENT=web`), so this wasm is **not** runnable under Node as built.

**Not tested:** running it, the main loop (the guard keeps the blocking `while` loop, which would starve the JS event loop without Asyncify/JSPI), the WebSocket listener (`--enable-websocket` needs libwebsockets, not built here), loading a game DLL from MEMFS. See `throwaway-patch.diff` (103 lines, two files).
