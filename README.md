# NakedWASI

**Run standard WebAssembly applications directly on NakedInfra without conventional guest operating systems.**

`NakedWASI` is a lightweight, capability-based, **100% SPARK/Ada** implementation of **`wasi_snapshot_preview1`** for [NakedInfra](https://github.com/nakedinfra). Zero POSIX, zero host libc, zero ambient authority.

```text
Standard WASI Application (.wasm)
              |
          NakedWasm
              |
          NakedWASI  (100% SPARK, 102/102 proved)
              |
          NakedABI
              |
     NakedCore / NakedBus
              |
          NakedHyper
              |
      Physical Hardware
```

## Verified Status (Honest Engineering Summary)

| Item | Status | Evidence |
| --- | --- | --- |
| SPARK formal proof (`src/nakedwasi*.ad[sb]`) | **100% Proved** | **`gnatprove --level=2`: 102/102 checks proved** (48 Flow, 54 Provers, 0 errors, 0 warnings, 0 `pragma Assume`) |
| Unit & security tests (`tests/test_nakedwasi.adb`) | **Verified** | **5/5 PASS** (all Preview 1 subset calls + `EACCES`, `EBADF`, `EFAULT`, `ENOSYS`, `proc_exit` FD cleanup) |
| WASI Preview 1 subset | **Implemented** | `args_sizes_get`, `environ_sizes_get`, `fd_write`, `fd_read`, `fd_close`, `fd_fdstat_get`, `clock_time_get`, `clock_res_get`, `random_get`, `proc_exit`, `sched_yield`, `poll_oneoff` (`ENOSYS`) |
| TLA+ model (`specs/NakedWASI.tla`) | **Authored** | FD cleanup + valid caps invariants (TLC CI run pending) |
| `args_get` / `environ_get` full vector marshaling, `wasi:sockets`, `wasi:filesystem`, `NakedWasm` host-import wiring, WASI 0.2/0.3, official `wasi-testsuite` | **Planned (next milestones)** | Hardware `RDRAND`/`RNDR` hook to replace deterministic `PRNG_Seed` stream on bare-metal |

## License

Apache License 2.0 (`LICENSE`).
