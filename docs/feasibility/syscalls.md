# Observed syscall, socket and file inventory (local Docker, 2026-11-28)

**How collected** (all **[measured]** this session; reproducible from `experiments/strace-server/README.md`):
- Image built from this worktree's `server/Dockerfile` (tag `csjs-feasibility-server:base`, 1015 files, 46.4 MB of files in `/csjs` + license), plus a throwaway wrapper that adds `strace` inside the image. Local Docker only, host unchanged.
- Game data mounted **read-only** from the user's existing directory, never copied. Server started as in `make server-run` (`+hostname CSJS +maxplayers 16 +map de_dust2`), ports bound to 127.0.0.1.
- Three runs of 40 s each: `strace -f -c` (counts), `strace -f -e trace=file,network,process -s 96` (inventory), and a plain run (no strace) for memory.
- Load: server idle on `de_dust2` plus a probe: 2 UDP out-of-band queries (`info 48`, `getchallenge`), 1 HTTP `GET /healthz`, 1 WebSocket upgrade on `/ws` with one binary frame. **No real game client joined.** Per-player traffic, round play, bots and map changes are therefore **not measured**.
- **strace slows the server heavily.** Counts and the file/socket inventory are valid. Time columns and anything derived from them (tick rate, µs per call) are **not valid** and are not used below.

## Process model [measured]
- One process, **one thread** (`Threads: 1`), no `clone`, `fork`, `vfork`, or second `execve` in the inventory trace (the only `execve` is the launch). The DNS-resolver thread in `net_ws.c` was never started in this scenario.
- 32-bit x86 process (syscalls reported under "32 bit mode": `_llseek`, `mmap2`, `statx`, `set_thread_area`).

## Syscall counts (`strace -f -c`, 53,075 calls in 40 s, 3,358 errors)
| Group | Calls (rounded) | Notes |
|---|---|---|
| File reads | `read` 16,080; `_llseek` 17,085; `close` 2,474 | Seek-heavy random access into BSP/WAD/MDL files |
| Path lookups | `statx` 5,788 (42 errors); `openat` 4,403 (1,935 errors); `getdents64` 2,488; `readlink` 51 | Search-path probing across `/data`, `./`, `valve/`, `cstrike/` |
| Frame loop waiting | `clock_nanosleep` 662; `pselect6` 668; `poll` 667 | Sleep plus `select` on stdin (console), `poll` from libwebsockets. Counts are strace-distorted |
| UDP receive polling | `recvfrom` 1,327 (1,325 `EAGAIN`) | Non-blocking poll of the UDP socket once per frame |
| Output | `write` 877 | Console and log output |
| Memory | `mmap2` 154, `munmap` 71, `brk` 93, `mprotect` 52, `mremap` 2 | `mprotect` is used by the loader and by AMXX/hamsandwich-style hooking [inferred] |
| Network setup/use | `socket` 3, `bind` 3, `listen` 1, `accept` 2, `setsockopt` 9, `sendto` 2, `send` 3, `recv` 4, `shutdown` 2, `getsockname` 3, `getpeername` 1 | Detail below |
| Other | `ioctl` 39, `fcntl64` 13, `rt_sigaction` 10, `prctl` 6, `getrandom` 3, `getcwd` 5, `chdir` 1, `mkdir` 1, `uname` 2, `sysinfo` 1, `eventfd2` 1 | |

Not used at all in this run: `clone`, `futex`, `epoll_*`, `clock_gettime`/`gettimeofday` as real syscalls (probably served by the vDSO, which strace does not see **[inferred]**), `fork`, `execve` beyond launch, `connect`, any `ptrace`/`mmap` with `PROT_EXEC` of anonymous memory was **not checked** (I did not trace `mmap` flags).

## Sockets [measured, `strace -e trace=network`]
| fd | Type | Bind | Purpose |
|---|---|---|---|
| 36 | `AF_INET`, `SOCK_STREAM` | `0.0.0.0:27016`, `listen(4096)`, `TCP_NODELAY`, `SO_REUSEADDR` | libwebsockets listener: serves `GET /healthz` (200 HTML, 238 B) and `GET /ws` (101 Switching Protocols, then binary frames) |
| 37 | `AF_INET`, `SOCK_DGRAM` | `0.0.0.0:27015`, `SO_BROADCAST`, `SO_REUSEADDR` | Game UDP |
| 38 | `AF_INET6`, `SOCK_DGRAM` | `[::]:27015`, `IPV6_V6ONLY` | Game UDP over IPv6 (polled with `recvfrom` as often as the IPv4 socket: 657 vs 658 calls in the inventory trace, almost all `EAGAIN`) |
| 39 | accepted TCP | per connection | WebSocket and HTTP clients |

- A UDP `info 48` got a reply on the same socket (`CSJS: wrong version`, 29 B) and `getchallenge` got a challenge (25 B).
- The same `info 48` payload sent as a WebSocket binary frame got a 31 B binary frame back: the WS path carries the same engine packets as UDP, with a 2-byte frame header. This is the transport that would survive in a Worker.
- No outbound `connect`, no DNS (`getaddrinfo` not exercised), no multicast.
- The HTTPS warning in the console log (`CA bundle 'cacert.pem' not found`) and the libssl/libcrypto/libcap/libz mappings come from libwebsockets, not from game logic.

## Files [measured, `strace -e trace=file`]
- **Opened successfully:** 817 unique files, 41 unique directories; 68 unique paths failed to open (1,935 failures total, mostly the same few paths probed repeatedly under `/csjs`).
- **By area:** `/data/cstrike/sound` 251, `/data/cstrike/models` 136, `/data/valve/sound` 63, `/data/cstrike/events` 30, `/data/cstrike/maps` 27, `/data/cstrike/sprites` 24, `/data/valve/sprites` 16, `/data/valve/models` 13, and 188 under `cstrike/addons/amxmodx` (configs, language files, plugins).
- **Game data touched:** 598 unique files under `/data`, **236 MB** by file size (WAD 108 MB, BSP 81 MB, MDL 37.5 MB, SPR 4.4 MB, WAV 4.3 MB). This is the sum of the sizes of files that were opened, not bytes read. The complete game-data directory is 762 MB. The BSP count (25) shows the server opens several maps besides `de_dust2` (plausibly mapcycle/map-list scanning, not confirmed), and `de_dust2.bsp` itself was opened 42 times.
- **Opened for write or create (all inside the container, 3 files):** `cstrike/addons/amxmodx/configs/cmdaccess.ini`, `cstrike/addons/amxmodx/logs/L20261128.log`, `cstrike/addons/amxmodx/data/csstats.dat`. `mkdir` once. Nothing writes to `/data`.
- **Config and code files:** `cstrike/gameinfo.txt`, `valve/gameinfo.txt`, `cstrike/server.cfg`, `cstrike/mapcycle.txt`, `addons/metamod/{plugins,config}.ini`, AMXX `.ini`/`.cfg` files, `.amxx` plugins.

## Shared objects actually loaded [measured]
| Loaded by | Object |
|---|---|
| ld.so (launch) | libm, libwebsockets.so.17, libgcc_s, libc, libdl, libssl.so.3, libcrypto.so.3, libcap.so.2, libz.so.1, libpthread, libstdc++ |
| engine `dlopen` | `/csjs/filesystem_stdio.so`, then `metamod.so` (`-dll`) |
| Metamod `dlopen` | `/csjs/cs_server.so` (ReGameDLL, from `gamedll` in `config.ini`), `amxmodx_mm_i386.so` (from `plugins.ini`) |
| AMXX `dlopen` | **only** `hamsandwich_amxx_i386.so` and `csx_amxx_i386.so` (the other 11 shipped module `.so` files were never opened) |

So a four-level chain runs today (engine -> Metamod -> ReGameDLL and AMXX -> two AMXX modules). The shipped `.so` modules that were not opened (`engine`, `fakemeta`, `fun`, `geoip`, `json`, `mysql`, `nvault`, `regex`, `sockets`, `sqlite`, `cstrike`) are not needed by the shipped plugin list in this scenario. This holds for the stock plugins only; the user's `users.ini` or extra plugins could load more.

## Memory and resources [measured, plain run, no strace, idle with map loaded about 20 s after start]
| Metric | Value |
|---|---|
| `VmHWM` (peak RSS) | 157.6 MB (about 154 MiB) |
| `VmSize` | 172.1 MB; `VmData` 153.4 MB |
| `docker stats` | 146.6 MiB, CPU 0.08 % |
| Threads, open fds | 1, 39 |

This is a native 32-bit process including glibc, libstdc++, libwebsockets/OpenSSL, the ~46 MB of code and AMXX data, and file cache pages mapped by the engine. It is not an estimate of a wasm heap. It **exceeds Cloudflare's 128 MB per-isolate limit** (see `FEASIBILITY.md`) before any player joins, but the native figure includes libraries that a wasm build would not carry, so this is a warning sign and not a proof.

## What is not covered
- Real client join, gameplay, bots, round restart, map change, player disconnect (these exercise `SV_DropClient`, the function AMXX detours).
- Memory under 16 players and CPU per frame without strace (needs a real client or load generator).
- `getaddrinfo`/DNS thread, `-daemonize`, rcon, HTTPS.
- Executable-memory use (`mmap`/`mprotect` flags) by AMXX/hamsandwich: not traced.
