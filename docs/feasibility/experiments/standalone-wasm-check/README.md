# standalone-wasm-check

**Question:** what would a non-JS wasm runtime (for example wasmtime) have to provide for the engine's networking and dynamic loading if built with the pinned Emscripten?

**Command:** `./run.sh` (compile/link only with `emscripten/emsdk:4.0.23`, imports listed with Node's `WebAssembly.Module.imports`; nothing is executed). A tiny C file (`t_udp.c`) uses `socket`, `bind`, `recvfrom` and `dlopen`. Run 2026-11-28. wasmtime itself is not installed here, so nothing was run under it.

**Result**
- **A, `-sSTANDALONE_WASM`, sockets only:** imports `wasi_snapshot_preview1` (`proc_exit`, `fd_write`) plus Emscripten-specific `env.__syscall_socket`, `env.__syscall_bind`, `env.__syscall_recvfrom`. The socket calls are **not** WASI imports.
- **B, `-sSTANDALONE_WASM -sMAIN_MODULE=1`, with `dlopen`:** it links. 317 `env` imports, including `_dlopen_js`, `_emscripten_dlopen_js`, `_dlsym_js`, `__syscall_sendto/sendmsg/recvmsg`, plus 260 `GOT.func` and 14 WASI imports. Dynamic loading is delegated to host functions, which is what Emscripten's JS runtime normally supplies.
- **C, `-sMAIN_MODULE=1 -sENVIRONMENT=node` (the repo's way):** links.
- The pinned emsdk 4.0.23 has no `NODERAWSOCKETS` setting (`grep` over its `settings.js` and `src/`), although the current online Emscripten docs describe one (that docs site identifies itself as `7.0.2-git (dev)`). Settings present in 4.0.23: `JSPI`, `STANDALONE_WASM`, `PURE_WASI` (marked experimental), `MAIN_MODULE`, `SIDE_MODULE`, `PROXY_POSIX_SOCKETS`, `WASMFS`.

**What it shows:** with this toolchain a stock WASI runtime would still need custom host implementations for sockets and for `dlopen`/`dlsym`. **Not shown:** whether a newer emsdk changes this (not tried; the task limited me to 4.0.23); whether wasmtime can host those imports (its documentation was read only for the support tier of WASI proposals).
