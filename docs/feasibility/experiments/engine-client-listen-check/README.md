# engine-client-listen-check

**Question:** does the browser (client) engine build already contain the server half of the engine, i.e. what a listen server would need besides the game DLL?

**Command:** `./run.sh <outdir>` builds `game/engine` exactly like the `wasm-engine` stage of `game/client/Dockerfile` (`./waf configure --emscripten -T release`, `emmake ./waf build`, `EMCC_CFLAGS=-s USE_SDL=2`, pinned `emsdk:4.0.23`), compile/link only, then searches the produced `xash.wasm` for server-side strings. Run 2026-11-28; nothing was run.

**Result:** the build succeeds unchanged (5.08 MB `xash.wasm`). The wasm contains `Server Edicts Zone` (the server-game memory pool created in `sv_game.c`), `SV_LoadProgs`, `GiveFnptrsToDll` and `GetEntityAPI` strings (the game-DLL loader), `changelevel` and `maxplayers`. This agrees with `engine/wscript:179`, where `server/*.c` is part of the common source list for every build.

**What it shows:** the server code is already in the browser engine. **What it does not show:** that a listen server runs. Missing or untested: a server game DLL (ReGameDLL builds as a side module, see `../regamedll-emscripten`) placed in MEMFS (the client already creates an empty `/rodir/cstrike/dlls`, `client.ts:1407`); how `gameinfo.txt`/the loader names that DLL under Emscripten; and the `XASH_EMSCRIPTEN` network branches in `net_ws.c`, which route the server socket (`NS_SERVER`) to the same single-peer JS queue as the client, while `NA_LOOPBACK` packets are handled before those branches (`NET_GetLoopPacket`, `net_ws.c:1507`; sends to loopback return at `:1631`).
