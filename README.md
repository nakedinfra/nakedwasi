<p align="center">
  <img src="assets/logo.svg" alt="NakedWASI logo" width="128" height="128" />
</p>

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
| Integrated bare-metal stack (`nakedwasi_stack_kernel.elf`, **61 KB**) | **Verified live in QEMU** | `x86_64` (`-cpu max`, zero OS/libc/POSIX/C/JIT): **`NakedWasm` (`sum(10)=55`) → `NakedWASI` (`fd_write`) → `NakedABI` (`Log_Write`, `64 KiB` + `5 ms` budget) → `NakedCore` (COM1 + hardware `RDRAND`)**, live `EFAULT` + `ERR_OUT_OF_MEM` + `ERR_CPU_EXHAUST` + `proc_exit` cleanup |
| `args_get` / `environ_get` full vector marshaling, `wasi:sockets`, `wasi:filesystem`, `NakedWasm` automatic `import` section dispatch, WASI 0.2/0.3, official `wasi-testsuite` | **Planned (next milestones)** | Hardware `RDRAND`/`RNDR` integrated in stack kernel; host unit test uses deterministic `PRNG_Seed` |

## License

Apache License 2.0 (`LICENSE`).
