# regamedll-emscripten

**Question:** does ReGameDLL_CS (the game logic DLL, `BUILD_SERVER=ON`) compile and link as an Emscripten `SIDE_MODULE` with the same CMake setup the client wasm build uses?

**Command:** `./run.sh <outdir>` (copies `game/cs16-client` to `<outdir>/src`, builds in `emscripten/emsdk:4.0.23`). Then apply the throwaway patch to the copy and rebuild:
`cmake --build <outdir>/build -- -k` (see `throwaway-patch.diff`, 22 lines, two files). Run 2026-11-28.

**Result**
1. First attempt: failed at `appversion.h`. That was my harness (read-only source mount; the cmake step `appversion.sh` writes into the source tree), fixed by building a copy. Not a wasm finding.
2. Unpatched build on a copy: 7 compile errors, only two distinct causes:
   - `regamedll/public/tier0/platform.h:93`: `#error "Unsupported Platform."` (accepts only `_WIN32`, `__linux__`, `__APPLE__`).
   - `regamedll/game_shared/counter.h:44` (and the `extra/cssdk` copy): `#include <linux/limits.h>` not found.
3. After the throwaway patch (`|| defined __EMSCRIPTEN__` and `<limits.h>`), the whole library **compiled and linked** to `cs_emscripten_wasm32.wasm` (2.4 MB). Checked with Node `WebAssembly.Module.exports/imports`: it exports `GiveFnptrsToDll`, `GetEntityAPI`, `GetEntityAPI2`, `GetNewDLLFunctions`; it carries a `dylink.0` section (side module); it imports `dlopen`, `dlsym`, `gettimeofday` among 173 `env` imports, and 6,360 `GOT.mem`/`GOT.func` entries (normal for PIC side modules).

**What this does and does not show:** the code base has no hard x86-only blocker at compile time; only two platform-macro checks. It does **not** show that the module runs: nothing was executed, and struct-layout differences between i386 and wasm32 (for example `double` alignment is 4 on i386 System V but 8 on wasm32 [recalled, unverified]) were not tested.
