# amx-core-emscripten

**Question:** is the AMX Mod X scripting VM (the Pawn interpreter, `amxmodx/amx.cpp`) a self-contained piece that compiles under Emscripten in interpreter-only mode (no `JIT`, no `ASM32`, no NASM files)?

**Setup (2026-11-28):** public clones, none committed here: `ludufre/amxmodx` tag `v1.9.0-git5302-xash-git2` (HEAD `165f205f…`, with submodules), `alliedmodders/hlsdk` @ `a0edb779`, `alliedmodders/metamod-hl1` @ `18a10db6` (the same pins as `server/Dockerfile`). `./run.sh <amxmodx> <hlsdk> <metamod-hl1>` compiles `amx.cpp`, `amxcore.cpp`, `amxdbg.cpp`, `amxxfile.cpp` with the pinned `emscripten/emsdk:4.0.23`, then links them with `harness.cpp` and starts the result under Node. Nothing from the shipped tarballs is used.

**Result**
1. All four files compile (`amx.cpp` -> 32 KB object). Needed flags beyond the Makefile's: the three Linux macro spellings the headers test (`linux`, `__linux`, `__linux__`; Emscripten defines none of them), `-std=gnu++14` (the code uses `register`), and include paths for the HL SDK, Metamod and AMXX third-party headers.
2. **The VM is self-contained at link level, not at include level.** `amx.cpp` includes `amxmodx.h`, which pulls in the HL SDK and Metamod headers (so those headers are needed to compile). The only non-libc symbols the four objects need from the rest of AMX Mod X: `CLog::Log` (+ constructor/destructor), `g_log`, `amxmodx_debug`, `amxmodx_perflog`. The last three are used only by `amx_ExecPerf` (performance logging). `uncompress` comes from zlib (`-sUSE_ZLIB=1`).
3. With `harness.cpp` supplying those four, the objects link to a **19.9 KB wasm** that Node starts; it prints the table indices of `amx_Exec`, `amx_Init`, `amx_Register`.
4. Without `ASM32`/`JIT` and under a GNU-compatible compiler, `amx_Exec` is the "labels as values" indirect-threaded interpreter (`amx.cpp:1639-1649`, `goto *`); clang for wasm compiled it. That this is the path that was built is read from the guard, not from a disassembly.

**Not tested:** executing any Pawn code (`amx_Init` on a real image, `amx_Exec` of a public function), loading a `.amxx` container via `amxxfile.cpp`, native registration. The Pawn compiler source is in the same tree (`compiler/libpc300`), so a test script could be compiled from source instead of using the shipped `amxxpc` binary; building it was not tried.
