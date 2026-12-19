# RISC-V TinyML Accelerator on a Basys 3 FPGA

A 5-stage pipelined **RV32IM** RISC-V core written from scratch in SystemVerilog, extended with a **custom int8 dot-product instruction** (`dot4` / `dot4a`), and built into a small SoC on a Digilent **Basys 3** (Artix-7). You draw a digit with the mouse on a laptop, the picture goes over USB-UART, and the core classifies it on the board with an int8 MNIST neural network. The custom instruction makes it **3.9× faster** than plain RV32IM.

[![Demo: draw a digit on the laptop, the Basys 3 classifies it](docs/img/demo.gif)](docs/demo/demo.mp4)

*Draw a digit on the laptop, it goes over USB-UART, the RISC-V core on the Basys 3 classifies it. Full video (2 min): [docs/demo/demo.mp4](docs/demo/demo.mp4)*

| | |
|---|---|
| **ISA** | RV32I + M (mul/div) + 2 custom instructions (custom-0 opcode) |
| **Microarchitecture** | 5-stage pipeline (F/D/E/M/W), full forwarding, load-use stall, branch flush, multi-cycle divider |
| **Accelerator** | `dot4`: 4 signed int8 multiplies + adder tree in one cycle; `dot4a`: the same plus accumulate into `rd` |
| **Workload** | MNIST 784 → 32 → 10 MLP, int8 weights, 96.4 % test accuracy (float: 96.4 %) |
| **Speed-up** | 110 213 → 27 639 cycles per image (**3.99×**); on the board 4408 µs → 1105 µs at 25 MHz |
| **Verification** | official **riscv-tests: 49 / 51 pass** (rv32ui + rv32um; the other 2 are not applicable), plus self-checking tests for every stage |
| **FPGA** | Basys 3 (XC7A35T), 25 MHz, WNS +9.737 ns (Fmax ≈ 33 MHz), 1922 LUTs (9.2 %), 919 FFs, 16.5 BRAM tiles, 4 DSPs, 0.217 W |

---

## System overview

![System overview](docs/img/system_overview.png)

The laptop runs [`host/draw_digit.py`](host/draw_digit.py): you draw in a window, the script scales the drawing to 28 × 28 like MNIST, and sends `0xFF` + 784 pixel bytes at 115200 baud. On the FPGA, `uart_rx` receives them into a memory-mapped register, the program stores them into data memory, runs the network with `dot4a`, and replies with 46 bytes: the digit, all 10 output scores and the cycle count. The board also shows the result on the 7-segment display and LEDs. Flipping **SW15** switches between the accelerated and the plain RV32IM program path, so the speed-up can be seen live.

## The core

![Pipelined datapath](docs/img/pipeline_datapath.png)

Based on the pipelined design in Harris & Harris, *Digital Design and Computer Architecture, RISC-V Edition*, extended (orange) to the **full RV32I** instruction set: `jalr`, `lui`/`auipc`, all six branches, byte and halfword loads/stores with byte enables, and a wider ALU.

| Hazard | Solution |
|---|---|
| RAW, result in M or W | forwarding muxes on both ALU inputs (and on the `dot4a` accumulator) |
| load-use | 1-cycle stall of F and D + bubble in E |
| taken branch / jump | resolved in E, flush D and E (2-cycle penalty) |
| `div`/`rem` busy | stall F/D/E for the 32 iterations of the restoring divider |

**RV32M:** `mul`/`mulh`/`mulhsu`/`mulhu` use a single-cycle 33 × 33 signed multiplier (DSP48 blocks); `div`/`divu`/`rem`/`remu` use a 32-step restoring divider with an IDLE/BUSY/DONE state machine, including the RISC-V rules for divide by zero and overflow.

![Execute stage with the M unit](docs/img/rv32m_execute.png)

## The accelerator: `dot4` / `dot4a`

![Encoding](docs/img/dot4_encoding.png)

Two R-type instructions in the **custom-0** opcode space (`0001011`), so they never clash with standard RISC-V:

| Instruction | funct3 | Operation |
|---|---|---|
| `dot4  rd, rs1, rs2` | `000` | `rd = Σ (int8)rs1[8i+7:8i] × (int8)rs2[8i+7:8i]`, i = 0…3 |
| `dot4a rd, rs1, rs2` | `001` | `rd = rd + Σ …` (multiply-accumulate) |

![dot4 unit](docs/img/dot4_unit.png)

One `lw` brings in 4 pixels and one `lw` brings in 4 weights, so the inner loop of a neural-network layer drops from `lb, lb, mul, add` per weight to `lw, lw, dot4a` per **four** weights. `dot4a` needs the old value of `rd`, so the register file got a **third read port**, the ID/EX register a new 32-bit field, and the hazard unit forwarding and load-use detection for that third operand.

**Benchmark** (layer 1, 784 → 32, cycles counted by the testbench on this core):

| Version | Inner loop | Layer-1 cycles | Speed-up |
|---|---|---|---|
| plain RV32IM | `lb, lb, mul, add` per weight | 108 660 | 1.0× |
| `dot4` | `lw, lw, dot4, add` per 4 weights | 33 396 | 3.25× |
| `dot4a` | `lw, lw, dot4a` per 4 weights | 27 124 | **4.0×** |

## The neural network

784 → 32 (ReLU) → 10, trained on the PC ([`model/train_mnist.py`](model/train_mnist.py)) and quantised to int8 with integer-only inference that matches the hardware bit for bit:

```
x[k]   = pixel[k] >> 1                          (0..127)
acc[j] = b1[j] + Σ W1[j][k] · x[k]              (int32; dot4a does 4 terms per instruction)
h[j]   = clamp(acc[j] >> 11, 0, 127)            (ReLU + requantise)
out[i] = b2[i] + Σ W2[i][j] · h[j]
digit  = argmax(out)
```

Every testbench checks the board's 10 output scores against the Python model **exactly**, not just the predicted digit.

## The SoC

![SoC block diagram](docs/img/soc_block.png)

| Address | Register |
|---|---|
| `0x0000_0000` … | data RAM, 64 KB block RAM (weights, biases, image buffer) |
| `0x8000_0000` | LED (16 bits) |
| `0x8000_0004` | switches |
| `0x8000_0008` | 7-segment value (4 hex digits) |
| `0x8000_000C` | buttons |
| `0x8000_0010` | cycle counter |
| `0x8000_0014` | UART RX `{overrun, valid, data}`, any write = acknowledge |
| `0x8000_0018` | UART TX: read = busy, write = send byte |

- One **25 MHz** clock from the Clocking Wizard (MMCM), a 2-flip-flop synchronised reset.
- Instruction and data memories are **block RAM** read on the falling edge, so the pipeline needed no changes and keeps single-cycle memory access.
- `uart_rx` / `uart_tx`: 115200 8N1 (217 clocks per bit), receiver samples in the middle of each bit, rejects glitches and bad stop bits.

![UART receiver](docs/img/uart_rx.png)

## Verification

Each stage was built with a self-checking testbench, and every testbench was checked by **planting bugs** (mutation testing) to make sure it fails when it should.

| Testbench | What it proves | Result |
|---|---|---|
| [`sim/testbench.sv`](sim/testbench.sv) + [`programs/rv32i`](programs/rv32i) | every RV32I instruction, hazards, branches (book test + 2 own tests) | pass |
| [`sim/tb_riscv_tests.sv`](sim/tb_riscv_tests.sv) | **official riscv-tests**, 51 programs run in one simulation | **49 / 51** |
| `programs/rv32m` | mul/div with signs, divide by zero, overflow | pass |
| `programs/accel` | `dot4`/`dot4a` with signs, overflow, forwarding into the accumulator | pass |
| [`sim/tb_bench.sv`](sim/tb_bench.sv) | full MNIST inference, outputs = Python, cycle counts | pass |
| [`sim/tb_soc.sv`](sim/tb_soc.sv) | SoC: self-test, LEDs, buttons, decodes the real 7-segment pins | pass |
| [`sim/tb_board.sv`](sim/tb_board.sv) | all 20 stored test images through switches, timing, speed-up | pass |
| [`sim/tb_uart_unit.sv`](sim/tb_uart_unit.sv) | UART alone: bit timing, framing errors, glitches, 256-byte loopback | pass |
| [`sim/tb_uart.sv`](sim/tb_uart.sv) | whole demo: testbench plays the laptop over RsRx/RsTx | pass |

**riscv-tests** ([details](verification/riscv-tests/README.md)): all 43 `rv32ui` and 8 `rv32um` tests from [riscv-software-src/riscv-tests](https://github.com/riscv-software-src/riscv-tests), compiled unchanged with a bare startup file (the core has no CSRs). 49 pass. The 2 others are not applicable to this design: `fence_i` needs the Zifencei extension and writable instruction memory (the core is Harvard with read-only instruction memory), and `ma_data` needs misaligned access support or traps (the core has neither).

![Book testbench](docs/img/tb_book.png)

### Simulation results in Vivado (xsim)

All screenshots below are from behavioral simulation of this RTL in Vivado 2025.2.

**riscv-tests: 49 / 51 pass** (`tb_riscv_tests`, all 51 programs in one run):

![riscv-tests console](docs/img/vivado/console_riscv_tests.png)

**Load-use hazard.** `lw x14, 4(x13)` is followed by `addi x6, x14, 0`, which needs x14 before the load has returned. The hazard unit holds the fetch and decode stages for one cycle (`StallF`, `StallD`) and inserts a bubble in execute (`FlushE`). One cycle later the loaded value is ready and is forwarded to the waiting instruction.

![Load-use stall](docs/img/vivado/wave_load_use_stall.png)

**Taken branch.** The branch resolves in execute (`PCSrcE = 1`), the PC jumps from `0x210` back to `0x1e4`, and the two wrong-path instructions behind it are flushed (`FlushD`, `FlushE`). The forwarding selects (`ForwardAE`, `ForwardBE`) change every cycle as results are passed back from memory (2) and writeback (1).

![Branch flush](docs/img/vivado/wave_branch_flush.png)

**Multi-cycle divider** (`rv32um-div`, `div` of 20 / 6). The divider FSM goes IDLE, BUSY for 32 cycles (`cnt` 0..31, one quotient bit per cycle), DONE. While `DivBusyE` is high the pipeline is stalled (`StallF`, `StallD`, `StallE`) and a bubble goes to memory (`FlushM`). Result: Q = 3, R = 2.

![Divider](docs/img/vivado/wave_divider.png)

**`dot4a` accelerator during the MNIST inference** (`tb_uart`, layer 1). Four `dot4a` in a row each multiply 4 int8 pixels (`SrcAE`) by 4 int8 weights (`SrcBE`) and add to the accumulator. The first one reads the accumulator from the register file (`ForwardCE = 0`); the next three get it forwarded straight from the previous `dot4a` (`ForwardCE = 2`), so the chain runs one instruction per cycle with no stalls: 85514, 85402, 69087, 64184, 64144.

![dot4a chain](docs/img/vivado/wave_dot4a.png)

**UART receiver** (`tb_uart_unit`). The testbench sends 0x00, 0xFF, 0x55 at 115200 baud. `uart_rx` goes IDLE, START, DATA, STOP; `cnt` counts 217 clocks per bit, `bitn` counts the 8 data bits, and `shreg` fills LSB first (0x80, 0xC0 ... 0xFF and 0x7F, 0xBF ... 0x55). Each byte gives exactly one `rvalid` pulse.

![UART RX](docs/img/vivado/wave_uart_rx.png)

![UART unit test console](docs/img/vivado/console_uart_unit.png)

## FPGA results (Basys 3, XC7A35T, Vivado 2025.2)

| Resource | Used | Available | % |
|---|---|---|---|
| Slice LUTs | 1922 | 20 800 | 9.2 |
| – as logic / as memory (register file) | 1856 / 66 | | |
| Flip-flops | 919 | 41 600 | 2.2 |
| Block RAM tiles | 16.5 | 50 | 33 |
| DSP48E1 | 4 | 90 | 4.4 |

Timing at 25 MHz: **WNS +9.737 ns**, no failing endpoints (Fmax ≈ 33 MHz). Total on-chip power 0.217 W (0.144 W dynamic).

### On the real board

A drawn **7**, classified with plain RV32IM instructions (SW15 off) and with the `dot4a` accelerator (SW15 on). In both modes the board gives exactly the same 10 outputs as the PC model; the accelerator does it in a quarter of the time.

| Plain RV32IM: 110 212 cycles = **4408 µs** | With `dot4a`: 27 640 cycles = **1106 µs** |
|---|---|
| ![Laptop, plain RV32IM](docs/img/board/laptop_rv32im.jpg) | ![Laptop, dot4a](docs/img/board/laptop_dot4a.jpg) |
| ![Board shows 4408 us](docs/img/board/board_time_rv32im.jpg) | ![Board shows 1105 us](docs/img/board/board_time_dot4a.jpg) |

Holding btnU shows the inference time in µs on the 7-segment display. Normally the display shows `count | A or C | digit`: below, `03 A 7` means third image, **A**ccelerator mode, predicted digit **7**.

| | |
|---|---|
| ![Board result 03A7](docs/img/board/board_result_7.jpg) | ![Board result](docs/img/board/board_result_2.jpg) |

## Repository layout

```
rtl/core/        pipelined RV32IM core + dot4 unit (riscvpipe is the core top)
rtl/soc/         soc_top (board top), mmio, sevenseg, uart_rx, uart_tx, imem, dmem
rtl/legacy/      single-cycle core and the original book-style top (history)
ip/              Clocking Wizard (clk_wiz_0.xci, 100 -> 25 MHz)
constraints/     Basys 3 pin + clock constraints
sim/             all testbenches (top.sv = core + memories for the program tests)
programs/        assembly sources (.s) and memory images (.txt/.mem) for every stage
verification/    official riscv-tests: memory images, disassembly, startup file
model/           training + int8 quantisation script and the trained model
host/            draw_digit.py: draw on the laptop, send to the board
tools/           assembler and generators that produced the programs and data files
docs/img/        diagrams
```

## Build and run

**Board demo**
1. Create a Vivado project for the XC7A35T-1CPG236C with all files in `rtl/core` and `rtl/soc`, `ip/clk_wiz_0.xci` and `constraints/basys3_soc.xdc`. Top = `soc_top`.
2. Add `programs/uart/uart_mnist.mem` and `programs/board_mnist/mnist_dmem.mem` as design sources (Vivado treats them as memory files, so `$readmemh("uart_mnist.mem")` finds them in both simulation and synthesis).
3. Generate the bitstream and program the board.
4. On the laptop: `pip install pyserial numpy`, then `python host/draw_digit.py COM5` (your COM port). `--test` sends the 20 stored test images, `--offline` runs without a board.

**Simulation**: add the testbench you want from `sim/` as a simulation source, set it as top, and type `run all`. The program tests use `sim/top.sv` with the program file loaded in `imem`. The riscv-tests testbench needs the `DIR` path at its top set to the `verification/riscv-tests/mem/` folder. (`sim/clk_wiz_0_sim.sv` is only for Icarus Verilog, which has no Xilinx IP; don't add it in Vivado.)

## Acknowledgements

- Pipeline structure follows Harris & Harris, *Digital Design and Computer Architecture, RISC-V Edition*.
- [riscv-tests](https://github.com/riscv-software-src/riscv-tests) by the RISC-V community.
- MNIST dataset by Y. LeCun, C. Cortes and C. Burges.

