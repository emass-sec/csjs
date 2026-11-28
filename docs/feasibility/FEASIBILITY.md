# Could the CSJS dedicated server run as WebAssembly? Feasibility report

Date: 2026-11-28 (revised after a scope change: this is a **learning project**, so the verdict is given per target instead of one overall verdict, and cost-versus-production reasoning is dropped). Branch `wasm-server`. Research only: no working port was built, **nothing was run as a wasm game server**, and nothing was changed outside `docs/feasibility/`.

Evidence tags: **[repo]** read in this worktree, **[upstream]** read from an upstream repo or docs page on 2026-11-28, **[measured]** observed by running the native image under Docker, **[tested]** result of a compile/link-only Emscripten experiment in `experiments/`, **[inferred]** my reasoning, **[recalled]** from memory and not checked. Companion files: `components.md`, `syscalls.md`, `plan.md`, `sources.md`, `experiments/`.

## Verdict per target

| Target | Verdict | Confidence | Why (all items verified or tagged) | Gating blockers |
|---|---|---|---|---|
| **(a) Node.js on a VM** | **Feasible with caveats**: the realistic place to get a headless wasm server running | Medium | The three code components we need built or linked under Emscripten with small patches **[tested]**; Node allows runtime wasm compilation, so Emscripten `dlopen` of side modules is available **[measured: `WebAssembly.compile` ran in Node; upstream: Workers differ]**; pinned emsdk 4.0.23 has `MAIN_MODULE`/`SIDE_MODULE`, `JSPI`, `ASYNCIFY`, `NODERAWFS` **[measured: settings.js]**. **Caveat:** the documented `-sNODERAWSOCKETS` (real host UDP/TCP for Node) is **not in the pinned 4.0.23** **[measured]**, so UDP needs a custom host transport or a newer emsdk (not tried). Nothing has run as wasm yet | B3, B4, B5, B6, B7, B8, B10 |
| **(b) Standalone wasm runtime (for example wasmtime)** | **Not a drop-in; feasible only with a custom host or a WASI port.** I would not call it feasible with the current code and pinned toolchain | Medium-low (wasmtime itself not run) | Emscripten standalone output imports sockets as `env.__syscall_socket/bind/recvfrom`, not WASI **[tested]**, and with `MAIN_MODULE` it imports `_dlopen_js`/`_dlsym_js` from the host **[tested]**; a stock runtime supplies neither. WASI 0.2 defines `wasi:sockets` (TCP and UDP) **[upstream]**, and wasmtime's tier page lists the `wasi-sockets` proposal and calls `wasi-threads` an unstable proposal **[upstream, tier row not extracted]**, but Emscripten's output does not target them **[tested]**. wasi-sdk says threads are experimental and dynamic linking is "supported but not as fully baked as static linking" **[upstream]**. Static linking everything into one module avoids `dlopen` but needs engine work (B9) | B8, B9 plus everything in (a) |
| **(c) Browser (listen server in the existing client build)** | **Plausible, and the shortest path to a running server; not demonstrated.** Single local player only | Medium | The client-style engine wasm already contains the server half (`Server Edicts Zone`, `SV_LoadProgs`, game-DLL entry-point strings; `server/*.c` is in every build's source list) **[tested, repo]**. ReGameDLL compiles and links as a side module **[tested]**. The client already creates an empty `/rodir/cstrike/dlls` in MEMFS and precompiles libraries before `dlopen` **[repo]**. Loopback packets bypass the JS network shim **[repo: `net_ws.c:1507`, `:1631`]**. A browser cannot accept inbound connections: the Emscripten docs say "direct access to TCP sockets is not possible from web browsers" **[upstream]**, so other players could not join this server without a relay (not investigated) | B3, B4, B14 (and B2 if plugins were wanted) |
| **(d) Cloudflare Workers / Durable Objects** | **Not feasible** for this code base | Medium-high on the documented limits; medium on memory | Documented walls: runtime wasm compilation is disallowed (`WebAssembly.compile`, `instantiate` with a buffer, `eval`, `new Function`), so `dlopen` cannot work; 128 MB per isolate including wasm, while the native server idles at 152-158 MB **[upstream, measured]**; `Date.now()` does not advance during execution **[upstream]**; no UDP, WebSocket-only inbound **[upstream]**. I checked only Cloudflare among hosting platforms and make no claims about others | B9, B12, B13 |

Reading the table: (c) and (a) are the two targets where I expect a first running server; (b) and (d) are mainly useful for learning what breaks.

## Blocker register
Each blocker has an ID used by the targets above and by `plan.md`, which assigns it to a learning stage.

| ID | Blocker | Evidence | Applies to |
|---|---|---|---|
| B1 | AMX Mod X core built with `JIT`, `ASM32` and x86 NASM sources | `AMBuilder` **[upstream]**. **Addressed at compile level:** the interpreter-only core (`amx.cpp`) compiles and links to a 19.9 KB wasm that Node starts, needing only 4 stub symbols from the rest of AMXX **[tested]** | all (if AMXX is wanted) |
| B2 | AMXX hooks the engine's `SV_DropClient` with a machine-code detour through a hard-coded struct offset `0x64b40`; `hamsandwich`, `cstrike`, `engine` (and the AMXX core) import `mprotect` and `dlsym`/`dladdr` | `server/amxx-xash.patch`, Dockerfile static assert **[repo]**; `nm -D` **[measured]**; what the modules do with them not analyzed | a, b, c, d (only if AMXX is wanted) |
| B3 | Platform-macro checks that Emscripten fails: ReGameDLL (`platform.h:93`, `<linux/limits.h>`), Metamod-P (`linux`, `__linux` spellings, 3 ELF/glibc files), AMXX (`linux`, `register`) | **[tested]**; all small | a, b, c |
| B4 | Struct layout and ABI: engine and DLLs are rebuilt together so they agree with each other, but anything compiled against i386 offsets differs on wasm32 (`double` alignment is 4 on i386, 8 on wasm32 **[recalled]**; offset `0x64b40` changes) | **[repo]** for the offset; layout test not run | a, b, c, d |
| B5 | The engine's dedicated build has no wasm target: `XASH_EMSCRIPTEN` branches in `net_ws.c` and `host.c` are client-only and break `--dedicated` | **[tested]**: guarding them gives a linking 0.99 MB `xash.wasm` | a, b, d |
| B6 | Blocking frame loop (`while ... COM_Frame`, `Host_Autosleep`, `select`) must yield to the host (Asyncify, JSPI or a restructured loop) | **[repo, measured]**; flags exist in 4.0.23 **[measured]**; cost not measured | a, b, d |
| B7 | Web-oriented link flags (`ENVIRONMENT=web`, SDL, GL) in `engine/wscript`; a Node target needs different flags | **[repo]**; the dedicated link above used them unchanged | a, b |
| B8 | Transport: libwebsockets has no wasm port here; sockets differ per host; the stock Emscripten branch is single-peer. UDP in Node needs `NODERAWSOCKETS` (absent in 4.0.23) or a custom JS/host shim | **[repo, measured, tested]**; WS and UDP carry the same engine packets **[measured]** | a, b, d |
| B9 | Dynamic-loading chain (engine -> Metamod -> ReGameDLL and AMXX -> AMXX modules, 6 game-side `.so` loaded today): needs runtime compile (fine in Node and the browser), host-provided `dlopen` imports (standalone runtimes), or static linking (the only option in Workers). The engine only has an `XASH_STATIC_LIBS` flag consumed in `common/defaults.h:102`; static game-DLL loading is not implemented **[inferred]** | **[measured, tested, repo, upstream]** | b, d |
| B10 | Game data: 762 MB total, 236 MB opened for `de_dust2`; needs NODERAWFS/NODEFS (Node), MEMFS in the browser, no good option in Workers | **[measured]** | a, c, d |
| B11 | Metamod-P ELF specifics (`_DYNAMIC`/`link_map` walk, glibc mutex macro, `.symver`); its x86 `dlsym` code patch is compiled out by `XASH_DLSYM_META` | **[tested, upstream]** | a, b, c, d (only if Metamod is wanted) |
| B12 | Memory: native peak RSS 152 MB (engine + ReGameDLL) to 158 MB (with Metamod and AMXX) against a 128 MB isolate limit | **[measured, upstream]**; native figure, not a wasm one | d |
| B13 | Worker clock does not advance during code execution; DO CPU budget per request | **[upstream]** | d |
| B14 | Browser listen server specifics: server DLL placement and naming under Emscripten, `NS_SERVER` sharing the client's JS queue, no inbound connections | **[repo, upstream]**; not run | c |

### What no target needs
No closed-source code binary is in the runtime, so no reverse engineering is needed; none was done.

## Q1. Inventory of the server runtime
Full table with version, license, source availability, minimal-server need, wasm blockers and swap candidates: **`components.md`**. What ends up in the image (`server/Dockerfile`, 1,015 files, 46.4 MB, **[repo, measured]**):

| Component | Built from source here? | License (what I checked) |
|---|---|---|
| Xash3D FWGS fork `xash` and `filesystem_stdio.so` (`game/engine`, version 0.99; no upstream SHA recorded, vendored in one commit) | Yes | GPL-3.0-or-later, from file headers and `LICENSE` §2 **[repo]**; no LICENSE file in `game/engine` root |
| ReGameDLL_CS 5.30.0 as `cs_server.so` (`game/cs16-client/3rdparty/ReGameDLL_CS`) | Yes | MIT; moved from GPLv3 in July 2025; `extra/cssdk` subtree is GPLv3 **[repo]** |
| Metamod-P 1.21p37 (`metamod.so`, fork `ludufre/metamod-p`, release `v1.21p37-xash3d-git2`) | **No, prebuilt tarball** (sha256-pinned; matches GitHub digest) | GPL-2.0 with HL-engine linking exception, from the source header **[upstream]** |
| AMX Mod X 1.9.0-git5302 xash fork: core `amxmodx_mm_i386.so` and `geoip` | Yes, plus `server/amxx-xash.patch` | GPL-3.0-or-later with "additional exceptions" per source header; the referenced `LICENSE.txt` is not at the repo root **[upstream]** |
| AMXX base + cstrike tarballs: 13 other module `.so` files (geoip is replaced by our rebuild; only 2 are loaded), 21 enabled stock plugins, compiler, data | **No, prebuilt** | GPL, inferred from the same tree |
| HL1 SDK material (headers in engine and ReGameDLL; `licenses/valve-hl1-sdk/LICENSE` shipped in the image). Build-only: `alliedmodders/hlsdk` @ `a0edb779` carries a "Half Life 1 SDK LICENSE", `alliedmodders/metamod-hl1` @ `18a10db6` is GPL-2 with the HL linking exception | n/a | Valve HL1 SDK license: free distribution only, license file must accompany it, commercial use needs Valve's permission **[repo, upstream]** |
| `libwebsockets17:i386`, `libstdc++6:i386`, libc | Debian packages | libwebsockets MIT **[recalled]** |
| `game/cs16-client` client libraries | Built for wasm for the browser only; not loaded by the server | GPL-2.0-or-later plus HL-engine linking exception **[repo]** |
| Game assets (maps, models, sounds, WADs, `liblist.gam`, ...) | Not in repo or image; user's own files in `game-data` | Proprietary, Valve; `LICENSE` §3 grants nothing **[repo]** |

Which stock AMXX pieces are used at runtime **[measured]**: only `hamsandwich` and `csx` modules were loaded; the other 11 shipped `.so` files were never opened.

## Q2. Open source or closed source?
- **Source available for every code component** (engine, ReGameDLL, Metamod-P, AMXX, modules): yes. **Nothing in the runtime image is closed-source code** **[repo, inspected]**; there is no Valve `mp.dll`/`cs.so` in the Dockerfile.
- **Binary-only in our build (source exists upstream, we do not compile it):** `metamod.so`, and from the AMXX tarballs the modules `engine`, `fakemeta`, `fun`, `hamsandwich`, `json`, `mysql`, `nvault`, `regex`, `sockets`, `sqlite`, `cstrike`, `csx`, the compiled `.amxx` plugins (their `.sma` sources ship in the same tarball), plus the compiler `amxxpc` / `amxxpc32.so` (its source is in the AMXX tree under `compiler/`). Whether each binary matches its source cannot be confirmed from the pins alone **[inferred]**. These were inspected only with `tar -t`, `file`, `readelf -d`, `nm -D`; nothing was executed, disassembled or decompiled.
- **What we truly need:** for a bare server, only the engine, `filesystem_stdio.so` and ReGameDLL. Metamod exists today only to host AMXX **[repo]**. AMXX is only needed for admin, vote, stats and menu plugins.
- **Replacements:** ReGameDLL is already the open replacement for Valve's game library. For Metamod, Metamod-R is the usual alternative **[recalled, not checked]**. A game DLL can also be loaded without Metamod by pointing `-dll` at `cs_server.so`; the server started that way (engine + ReGameDLL only) **[measured]**. Gameplay equivalence without AMXX plugins was not tested with players.
- **Reverse engineering:** not needed and not done.

## Q3. What a wasm build has to solve

### Build
- **ReGameDLL [tested]:** side module after patching the platform check (`platform.h:93`) and a `<linux/limits.h>` include (`counter.h:44`). 2.4 MB wasm; exports `GiveFnptrsToDll`, `GetEntityAPI`, `GetEntityAPI2`, `GetNewDLLFunctions`.
- **Engine, dedicated [tested]:** `./waf configure --emscripten --dedicated` works; the build fails in `net_ws.c` (browser-client `XASH_EMSCRIPTEN` branches), then at link on `host.c`'s client-only branches. With them excluded it links (0.99 MB, 46 imports). Unchanged web link flags mean it is not runnable under Node yet.
- **Engine, client-style [tested]:** builds unchanged (5.08 MB) and already contains the server half.
- **Metamod-P [tested]:** 28/31 files compile; 3 failures are ELF/glibc specifics.
- **AMX core, interpreter-only [tested]:** compiles, links with 4 stub symbols to a 19.9 KB wasm, starts under Node (`experiments/amx-core-emscripten`). The full AMXX plugin layer (Metamod glue, detour, modules) is not tested.
- x86 intrinsics: ReGameDLL's CMake adds `-mtune=generic -msse3` when not in `XASH_COMPAT` mode or on x86/amd64 (`regamedll/CMakeLists.txt:108-112`) and `sse_mathfun.cpp` is in its source list; the engine's only inline asm outside third-party code is the debug-trap helpers in `engine/platform/platform.h` **[repo, grep-checked]**. The ReGameDLL compile passed without any SSE-related patch.
- **32-bit assumptions:** wasm32 keeps pointer width but not every layout (B4).

### Dynamic loading
- Xash `COM_LoadLibrary` -> `dlopen(RTLD_NOW)`, `COM_GetProcAddress` -> `dlsym`; the server resolves the DLL entry points by name **[repo]**. Metamod and AMXX do the same **[measured via `nm -D`, upstream source]**.
- **Existing proof in this repo [repo]:** the client engine is `MAIN_MODULE=1`; `filesystem_stdio`, the GL backend and the CS client/menu DLLs are `SIDE_MODULE=1`; JS writes the `.so`/`.wasm` bytes into MEMFS and precompiles them before `dlopen`, because Emscripten's `dlopen` instantiates synchronously (`scripts/prepare-runtime.mjs`, patched into generated `xash.js` with string replacement, so fragile across emsdk versions).
- That model needs runtime compilation: available in a browser and in Node (ran here), not in Workers (B9). With standalone output the loader becomes host imports (`_dlopen_js` etc., **[tested]**).
- Chain depth: today 4 levels with 6 game-side `.so` (`filesystem_stdio`, `metamod`, `cs_server`, `amxmodx_mm_i386`, `hamsandwich`, `csx`) plus system libraries **[measured]**; a stripped server needs engine -> ReGameDLL (+ `filesystem_stdio`).

### Main loop and timing
- Dedicated loop is a blocking `while( host.status != HOST_CRASHED ) COM_Frame(dt)` with `Host_Autosleep` **[repo]**; console input and rcon use `select`, libwebsockets uses `poll` **[measured, repo]**. Default `sys_ticrate` is 100 **[repo: `host.c:195`]**; whether production overrides it is not visible.
- Under Emscripten the loop must yield: Asyncify or JSPI (both settings exist in 4.0.23 **[measured]**; `emscripten_sleep` is documented with both **[upstream]**) or `emscripten_set_main_loop` (the existing client path). CPU cost for a 100 Hz loop is not measured.
- **Workers:** clock does not advance during execution; DO CPU budget resets per request/message **[upstream]**. Timer granularity not checked.

### Networking
- Observed sockets **[measured]** (details in `syscalls.md`): TCP `0.0.0.0:27016` (libwebsockets: `/healthz` and `/ws`), UDP `0.0.0.0:27015` (IPv4) and `[::]:27015` (IPv6; both polled once per frame). No outbound connections or DNS in this scenario.
- **Node:** the current online Emscripten docs describe `-sNODERAWSOCKETS` backing POSIX sockets with real host TCP/UDP (non-blocking sockets only, poll with Asyncify or pthreads) **[upstream]**; that docs site is the `7.0.2-git (dev)` version and the option is **absent from the pinned 4.0.23** **[measured]**. In 4.0.23 the default socket emulation is TCP over WebSockets **[upstream]**. So UDP needs a newer emsdk (untested) or a custom shim, as the engine's own browser branch does (`CSJS_BrowserNetSend/Receive` over one fake peer **[repo]**); a server needs the same with many peers (peer id <-> `netadr_t`).
- libwebsockets is dropped in wasm; WS handling (`net_websocket.c`, 307 lines) moves to the host: a Node WebSocket server forwarding to the engine's transport. The engine's own comment in `net_ws.c` already describes a "WebSocket gateway" that preserves UDP datagram boundaries **[repo]**.
- The same `info` payload sent as UDP and as one WebSocket binary frame both got an answer **[measured]**, so WS-only transport is not a protocol redesign.
- **Standalone runtime:** socket calls are `env.__syscall_*` imports, not WASI **[tested]**.
- **Browser:** no inbound connections; the existing client connects out to a WebSocket server **[repo: `client.ts`]**.

### Filesystem and memory
- Reads **[measured]**: 817 unique files in 40 s; 598 data files, 236 MB by file size (WAD 108 MB, BSP 81 MB, MDL 37.5 MB); full tree 762 MB. Heavy `_llseek`/`read`/`statx`/`getdents64`. Writes: 3 small files (AMXX log, `csstats.dat`, `cmdaccess.ini`). Data mount is read-only.
- **Options:** MEMFS (the browser way, all data in the wasm heap), NODEFS/NODERAWFS under Node (`NODERAWFS` exists in 4.0.23 **[measured]**; reads the host directory directly), host-provided storage (not evaluated).
- **Ceilings:** browser client build asks for 256 MiB initial, 2 GiB max **[repo]**; Workers 128 MB, 64 MiB worker size **[upstream]**. Native server: `VmPeak` 172 MB, `VmData` 153 MB, 39 fds **[measured]**. `XASH_LOW_MEMORY` exists, effect not measured.

### Threads, time, randomness, floating point
- **Threads [measured]:** one thread, no `clone`; the only thread in the engine source is the DNS resolver in `net_ws.c` **[repo]**, which did not start. Workers have no threading **[upstream]**.
- **Time:** `Platform_DoubleTime` uses `clock_gettime(CLOCK_MONOTONIC)`, sleeping uses `usleep`/nanosleep **[repo: `sys_posix.c:113-126`]**.
- **Randomness:** `getrandom` 3 calls and `/dev/urandom` opened **[measured]**.
- **Floating point:** wasm uses strict IEEE float/double without x87 extended precision **[recalled]**; the i386 native build's mode was not checked. The browser client already runs as wasm, so a wasm server may match client prediction better than the native one **[inferred]**. Not tested.

### Plugins
- Metamod's only plugin is AMXX **[repo]**; 21 stock AMXX plugins are enabled **[inspected]**. The server starts and loads a map with Metamod and AMXX removed **[measured]**, saving about 5 MB RSS.
- If AMXX is wanted: B1 is addressed at compile level; B2 (detour and hard-coded offset, module hooks) remains the real work.

## Q4. Where could it run, and is it worth it?
This is a learning project, so the per-target table at the top is the answer; value judgments about hosting are left out. What I verified about each target is in the table and the blocker register; what I did not verify is listed below. The native server (current setup) remains the working baseline and was not disturbed.

## Q5. Tools and effort

| Tool | Used for | Status here |
|---|---|---|
| Emscripten (emsdk 4.0.23 in Docker) | Compile/link tests; the real port; its `llvm-nm` for symbol checks | Used |
| `readelf`, `nm`, `file`, `objdump -p` | Identify shipped binaries and imports (no `ldd`) | `readelf`, `nm`, `file` used |
| `strace` (throwaway wrapper image) | Syscall, socket, file inventory | Used |
| Docker | Reproducible builds and runs | Used |
| Node.js | Run Emscripten output, inspect imports/exports | Used |
| `wabt`, `wasm-tools`, `binaryen` | Inspect, validate, Asyncify-transform, shrink | Not used (Node's `WebAssembly` API sufficed); needed for a real attempt |
| wasmtime, WASI SDK | Target (b) | **Not installed or run**; only docs read. Installing needs your approval |
| `cloc`, `ripgrep` | Size estimates, searches | Not installed here; `grep` used |
| Ghidra or any disassembler | Only for closed-source code with no open replacement | Not needed, not run |

Effort estimates are in `plan.md` (all guesses).

## Verified versus not verified
**Verified by running or reading directly:** every file in the image (1,015); license texts in the repo and the pinned build-only upstream repos; tarball hashes and contents; the native run, sockets, files, memory and thread count; six compile/link experiments (ReGameDLL, dedicated engine, client-style engine, Metamod-P, AMX core, standalone imports); Cloudflare, Emscripten, WASI and wasmtime docs as quoted. The online Emscripten docs I read are the `7.0.2-git (dev)` version, so anything taken from them was cross-checked against the pinned 4.0.23 where noted and is otherwise labeled as upstream docs only.

**Not verified:** anything running as wasm (including the AMX harness executing Pawn code); real-client join and gameplay under strace; per-frame CPU and memory with 16 players; whether production overrides `sys_ticrate`; wasmtime behavior (not installed); whether a newer emsdk provides `NODERAWSOCKETS` and since when; the licenses of libmaxminddb and libwebsockets; ReHLDS/Metamod-R status; Durable Object timer granularity and JSPI availability in Workers; i386 versus wasm32 float and layout differences; how `gameinfo.txt` names the server DLL under Emscripten; whether the browser engine's server path works with loopback.
