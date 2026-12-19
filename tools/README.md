# Generator scripts

These Python scripts produced the files in `programs/` and `model/`. They are kept for reference: the paths at the top of each script point at the folder they were developed in, so change those before running them.

| Script | Makes |
|---|---|
| `asm.py` | a small RV32IM + dot4/dot4a assembler: `.s` -> one hex word per line |
| `gen_tests.py` | `programs/accel/test4a_dot4`, `test4b_dot4a` (expected values from a Python golden model) |
| `gen_bench.py` | `programs/mnist_bench/*`: the 3 benchmark programs, weights, 20 test images |
| `gen_board.py` | `programs/board_mnist/*`: on-board program + 64 KB data memory image |
| `gen_uart.py` | `programs/uart/uart_mnist.*`: the UART demo program |
| `gen_tb_data.py` | `programs/uart/tb_images.mem`, `tb_expected.mem` for `sim/tb_uart.sv` |
| `mutation_check.py` | plants known bugs in the RTL and checks that a test fails for each |
