# strace-server

**Question:** which syscalls, sockets and files does the unmodified server use (local Docker only)?

**Setup (2026-11-28)**
1. `docker build --platform linux/amd64 -f server/Dockerfile -t csjs-feasibility-server:base .` from the repo root (the image
   from this worktree's Dockerfile, deliberately **not** tagged `csjs-public-server`).
2. `docker build --platform linux/amd64 -t csjs-feasibility-server:strace docs/feasibility/experiments/strace-server`
   (wrapper that only adds the `strace` package inside the image; the host is untouched).
3. `GAME_DATA=<your game-data dir> ./run.sh count|inv|plain <outdir> 40` runs the server with the game data mounted **read-only**
   (never copied), ports bound to 127.0.0.1, `--cap-add SYS_PTRACE`, and `quit` sent on stdin after 40 s.
4. While it runs: `python3 -I probe.py <outdir>/console-<mode>.txt` sends two UDP out-of-band queries, one HTTP `/healthz`, and
   one WebSocket upgrade plus one binary frame. **No real game client joined**, so per-player traffic is not in these numbers.
5. `python3 -I summarize_inv.py <outdir>/inv.txt` produces the file summary used in `../../syscalls.md`.

**Caveat:** strace slows the server a lot. Counts and the file/socket inventory are valid; timings (µs/call, "seconds") and
any rate derived from them are **not**. The memory numbers come from the separate `plain` run without strace.

**Raw traces** (`inv.txt`, 11.6k lines, 1.9 MB) are kept outside the repo; only summaries are committed.
