# metamod-emscripten

**Question:** do the Metamod-P sources (fork `ludufre/metamod-p`, branch `xash3d-fix`) compile under Emscripten?

**Setup:** `git clone --depth 1 --branch xash3d-fix https://github.com/ludufre/metamod-p.git` (HEAD `31758f38266bf6ba5e39c0860f914d1bb44a6108`, commit date 2026-01-23 23:04 -0300, about one minute before the `v1.21p37-xash3d-git2` release was published at 2026-01-24 02:05 UTC; that this commit is the release source is **inferred** from the timing). Then `./run.sh <checkout>`. Compile-only, source mounted read-only, flags from the Makefile plus `-Dlinux=1 -D__linux__ -DXASH_DLSYM_META`. Run 2026-11-28.

**Result:** 28 of 31 translation units compile unchanged (apart from the `linux` platform macro, which `osdep.h` tests literally; without it all fail with `"OS unrecognized"`). The 3 failures:
1. `engineinfo.cpp:302` `_DYNAMIC`: walks the ELF dynamic section and `r_debug/link_map` of the process to find the engine module. Pure ELF/glibc; no meaning in wasm.
2. `osdep_linkent_linux.cpp:74` `PTHREAD_RECURSIVE_MUTEX_INITIALIZER_NP`: glibc-specific constant (trivial).
3. `osdep_detect_gamedll_linux.cpp`: `.symver` inline assembler (`__longjmp_chk@GLIBC_2.x`), glibc symbol versioning (trivial to remove).

**Enabler found in the source:** the original Metamod-P patches the machine code of `dlsym` in memory with an x86 `jmp` (opcode 0xe9) plus `mprotect`. The Xash fork's Makefile defines `XASH_DLSYM_META`, which compiles that out (`init_linkent_replacement` just returns 1). The shipped `metamod.so` does not import `mprotect` (checked with `nm -D`), consistent with that path being compiled out. Read in source; not executed.

**Not tested:** linking, running, and the remaining behavior that depends on `dlopen`/`dlsym` of the game DLL (Metamod resolves entity export names in the game DLL by name).
