# Learning path: from a small wasm build to a running game server

This is a **learning project**, so the stages run from easiest to hardest and each one teaches one wasm concept and ends with a concrete "it works" check. Blocker IDs (B1 to B14) are defined in the register in `FEASIBILITY.md`; the table at the end says which stage takes care of each one. Targets (a) to (d) are the ones in the same file.

**Every effort figure is a guess** (one person, learning as they go, no wasm run yet). **Status today** only records what the compile/link experiments in `experiments/` already showed; no stage below has been completed as a *running* result, and nothing here has been executed beyond those experiments.

Rules that still apply: closed-source binaries are never reverse engineered without asking first (none is needed on this path); game files stay in `game-data` and are mounted read-only, never copied; the running native server and any cloud account are never touched; before installing system packages, wasmtime, or pulling an emsdk other than 4.0.23, ask.

| # | Stage | Teaches | "It works" check | Effort (guess) | Riskiest assumption |
|---|---|---|---|---|---|
| 0 | Read a wasm module | What a module is: imports, exports, linear memory; Emscripten JS glue versus standalone output | `emcc` a 10-line C program; `node` lists its imports and exports, once with default output and once with `-sSTANDALONE_WASM` | 0.5 day | none |
| 1 | AMX core VM, interpreter-only | Building a self-contained C++ interpreter for wasm; removing x86 JIT/assembly with preprocessor switches; what a "host-provided symbol" is at link level | **1a:** links and starts under Node (done). **1b:** Node loads a tiny `.amxx` through `amxxfile.cpp`, calls `amx_Init` and `amx_Exec` on a public function that returns 42 and prints 42 | 1a done; 1b 2-4 days | That the harness stays small once a real image needs `amx_Register` natives and the `.amxx` reader (not tried) |
| 2 | Side modules and `dlopen` (toy, then ReGameDLL) | `MAIN_MODULE`/`SIDE_MODULE`, `dylink.0`, GOT imports, synchronous instantiation versus precompile, `dlsym` by name; wasm32 struct layout versus i386 | **2a:** toy main `dlopen`s a toy side module under Node and calls a `dlsym`'d function. **2b:** the same main `dlopen`s ReGameDLL's side module, `dlsym("GiveFnptrsToDll")` and `GetEntityAPI` are non-null. **2c:** a small program prints `sizeof`/`offsetof` of the engine/DLL interface structs (`edict_t`, `entvars_t`, the DLL function tables) for native `-m32` and for wasm32, and the two outputs are diffed | 1 week | That the 6,360 `GOT` imports of ReGameDLL's wasm resolve against a main module built with `MAIN_MODULE=1` (not tried), and that layout differences stay confined to places we rebuild |
| 3 | **Browser listen server** (existing client build) | How the existing runtime really works: MEMFS layout, `precompileLibraries`, `client.ts`; how the engine loads a server DLL (`SV_LoadProgs`); loopback networking | In the browser console (tested in a normal or headless browser), `map de_dust2` followed by `status` shows the map loaded locally with the local player; server frames advance | 1-2 weeks | That the server DLL can be named and placed so the engine finds it under Emscripten (not traced), and that the `NS_SERVER` socket sharing the client's single-peer JS queue (`net_ws.c` Emscripten branch) does not steal loopback traffic |
| 4 | Dedicated engine under Node | Link flags and `ENVIRONMENT`; blocking loop versus the JS event loop (Asyncify or JSPI); `NODERAWFS` | `node` starts the engine, which prints its banner and answers `status` and `quit` typed on stdin | 3-6 days | That Asyncify or JSPI can wrap the engine's deep call stack at acceptable size and speed (neither measured) |
| 5 | Engine + ReGameDLL + map under Node | Mounting read-only host files (`NODERAWFS`), `dlopen` of a real module from the engine, ABI correctness at runtime | `status` shows `de_dust2` and `maxplayers 16`; the entity count equals the native server's (take that native number first: one `status` on the local image, which is not measured yet) | 1-2 weeks | That ReGameDLL and the engine agree on layout and that file I/O over `NODERAWFS` keeps up (native run: about 16k `read` and 17k `_llseek` calls in 40 s) |
| 6 | Networking | Host imports versus POSIX emulation; non-blocking sockets and `poll` in wasm; datagram boundaries; a WebSocket-to-UDP gateway | **6a:** a toy UDP echo works under Node (needs a newer emsdk with `NODERAWSOCKETS`, or a custom JS library; ask before pulling another emsdk). **6b:** the wasm engine answers `info` and `getchallenge` on UDP, same as `experiments/strace-server/probe.py` checks against native. **6c:** a Node `ws` gateway answers the same query over `/ws` and `/healthz`. **6d:** the browser client joins | 1-2 weeks | That per-client engine state does not depend on UDP source-address semantics the gateway loses; that 4.0.23 can be made to do UDP at all |
| 7 | Metamod-P | ELF and glibc assumptions in old C++; function-table interposition between modules; a deeper `dlopen` chain | Metamod's banner prints and `meta list` shows ReGameDLL as the game DLL | 3-6 days | That nothing else in Metamod beyond the 3 failing files (`_DYNAMIC`, glibc mutex macro, `.symver`) needs ELF facilities |
| 8 | AMX Mod X in the server | Why wasm separates code from data; replacing machine-code patching with another hook; what `mprotect` was doing | `amxx plugins` lists the stock plugins; a player joining and leaving fires the `client_disconnected` forward (what the `SV_DropClient` detour exists for) | 2-4+ weeks, or skip | That `hamsandwich`/`cstrike`/`fakemeta`/`engine` can run without code patching (they import `mprotect`, `dlsym`, `dladdr`; their use was not analyzed) |
| 9a | Standalone runtime (target b) | WASI versus Emscripten ABI; host-implemented imports; static linking as the alternative to `dlopen` | **Ask first to install wasmtime.** Stage 0's standalone hello runs under wasmtime; then the stage 2a toy runs with a host that implements `_dlopen_js`/`_dlsym_js`; then a UDP toy with host-implemented `__syscall_*` | 1-2 weeks for toys; engine 2-4+ weeks | That a host can implement Emscripten's dynamic-link imports faithfully (not tried), versus porting to wasi-sdk (its dynamic linking is "not as fully baked" per its README) |
| 9b | Workers/Durable Objects gate (target d) | Memory accounting in wasm; static linking; clock and timer semantics of a host | A statically linked, stripped server loads a map and `memory.buffer.byteLength` stays under 128 MB, with no runtime-compile or `eval` calls | 3-6 weeks; likely stops here | That heap can drop from about 152 MB native to under 128 MB (not measured as wasm) |

## Where each blocker is handled

| Blocker | Stage(s) | Status today |
|---|---|---|
| B1 AMXX `JIT`/`ASM32`/NASM | 1 (compile and run); 8 (inside the server) | Compiles, links and starts under Node **[tested]**; executing Pawn not tried |
| B2 `SV_DropClient` detour, offset `0x64b40`, module hooks | 8 | Not started; read from patch only |
| B3 platform-macro checks | 1 (AMXX), 2 (ReGameDLL), 7 (Metamod-P) | Patches identified for all three **[tested]** |
| B4 struct layout / ABI | 2c, 5 | Not tested |
| B5 engine dedicated build, client-only Emscripten branches | 4 | Two guards make it link **[tested]** |
| B6 blocking frame loop | 4 | Not tested |
| B7 web-oriented link flags | 4 | Not tested |
| B8 transport (libwebsockets, UDP in Node, multi-peer) | 6 | `NODERAWSOCKETS` absent in 4.0.23 **[measured]** |
| B9 `dlopen` chain | 2 (Node/browser), 9a (host imports), 9b (static link) | Side-module build works for ReGameDLL **[tested]** |
| B10 game data and filesystem | 3 (MEMFS), 5 (`NODERAWFS`) | Not tested |
| B11 Metamod-P ELF specifics | 7 | 3 files identified **[tested]** |
| B12 memory | 9b | Native figures only |
| B13 clock and DO CPU budget | 9b | Docs only |
| B14 browser listen-server specifics | 3 | Server code present in client wasm **[tested]**; rest not tested |

## Stage 9b exit criteria (stop unless all hold)
1. Static module size plus peak heap with one map loaded is below 128 MB (Workers per-isolate limit **[upstream]**).
2. No code path calls `WebAssembly.compile`, `instantiate(bytes)` or `eval` (disallowed **[upstream]**).
3. A Durable Object can run a regular timer at the chosen tick rate (not checked in this study).
4. Game data delivery works without holding hundreds of MB in MEMFS.

## Not in scope
Production hosting, a rewrite of the engine, changes to the browser client outside stage 3's experiment, and anything touching the running GCP server or a Cloudflare account.
