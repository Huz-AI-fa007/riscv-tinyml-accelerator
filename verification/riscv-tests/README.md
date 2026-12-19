# Official riscv-tests on your RV32IM pipeline

Source of the tests: https://github.com/riscv-software-src/riscv-tests (commit d11abcf, 2026-12-18), folders `isa/rv32ui` (43 tests) and `isa/rv32um` (8 tests).
Compiled with clang (`-march=rv32im`), unchanged, except for the startup file (see "What I changed" below).

## What is in this folder

| Path | What |
|---|---|
| `tb_riscv_tests.sv` | ONE testbench that runs all 51 tests in a row and prints a table |
| `mem/<test>.text.mem` | program for imem: 1024 words (padded with `nop`) |
| `mem/<test>.data.mem` | data for dmem, starts with `@800` = byte address 0x2000 |
| `dump/<test>.dump` | disassembly with addresses: read this when a test fails |
| `src/riscv_test.h` | the bare startup file that replaces the official `env/p/riscv_test.h` |
| `src/link.ld`, `src/build.sh` | how the files were built (code at 0x0, data at 0x2000) |

## Run it in Vivado (project C:/Users/huzai/Riscv_pipeline)

1. Copy this whole folder to `C:/Users/huzai/Riscv_pipeline/riscv-tests/`, so the .mem files are in `C:/Users/huzai/Riscv_pipeline/riscv-tests/mem/`. Do **not** add the .mem files to the Vivado project; the testbench opens them by path.
2. Add `tb_riscv_tests.sv` as a **simulation source** (Add Sources → simulation sources). Right-click it → **Set as Top**.
3. Check 3 lines in the testbench against your own files (same as `top_bram.sv`):
   - `riscvpipe rv(clk, reset, PCF, InstrF, MemWrite, DataAdr, WriteData, StoreDataM, ByteEnM, ReadDataM);`
   - `imem im(clk, PCF, InstrF);`  `dmem dm(clk, MemWrite, ByteEnM, DataAdr, StoreDataM, ReadDataM);`
   - The two `$readmemh(..., im.RAM)` / `dm.RAM` lines: your memory arrays must be called `RAM` (or change the name there).
4. Run Behavioral Simulation, then type `run all` in the Tcl console. It needs about 1.5 ms of simulated time.
5. Read the table in the Tcl console.

## What you should see

```
riscv-tests: 49 / 51 passed, 2 failed
```

with exactly these two marked "(expected: …)":

| Test | Result | Why it does not apply to this core |
|---|---|---|
| `rv32ui-fence_i` | TIMEOUT | it writes new instructions into memory and then runs them. Our instruction memory is separate (Harvard) and read-only, so the core never sees the new code. A core needs `fence.i` + a writable instruction path for this. |
| `rv32ui-ma_data` | FAIL #3 | it checks misaligned loads/stores (e.g. `lw` from address 0x2001). The spec lets a core either do them in hardware or raise a trap; our core has neither, so it is "not supported" rather than wrong. |

## When a test fails

`FAIL #n` means test case n failed. Two ways to find it:
- Open `dump/<test>.dump` and search for `addi gp, zero, 0x<n>` (gp = x3 holds the test number). The instructions right after it are that case.
- Or open the .S file on GitHub (`isa/rv64ui/<test>.S`, the rv32 file just includes it) and find `TEST_...( n, ...`: it lists the instruction, the inputs and the expected result.

`TIMEOUT` means the program never stored to 0x7F0: the core is stuck in a loop or jumped somewhere wrong. Add PCF to the waveform and look where it goes.

## What I changed compared with the official setup

The official startup code (`env/p/riscv_test.h`) sets up CSRs (`mtvec`, `mstatus`, `mhartid`), a trap handler and machine mode, and reports the result with `ecall`/`tohost`. Our core has no CSRs, so `src/riscv_test.h` replaces it with:
- `RVTEST_CODE_BEGIN`: set all registers x1..x31 to 0 (the official one does this too), then start the test.
- `RVTEST_PASS`: `li x31, 1; sw x31, 0x7F0(x0)` then loop forever.
- `RVTEST_FAIL`: `x31 = (gp << 1) | 1; sw x31, 0x7F0(x0)` then loop forever. Same value format as the official tohost.

The test files themselves (`TEST_RR_OP`, `TEST_LD_OP` … in `isa/macros/scalar/test_macros.h`) are used exactly as published. This is the normal way to run riscv-tests on a core without CSRs.

## Checked on my side

On the reference RTL (same design as yours) in Icarus: 49 / 51, with exactly the two above. With a planted bug (sra made logical instead of arithmetic), `rv32ui-sra` and `rv32ui-srai` fail at case 3, so the testbench does catch real bugs.
