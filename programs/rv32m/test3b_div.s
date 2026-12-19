# test3b_div: RV32M divide (div, divu, rem, remu) incl. divide-by-zero and overflow
# PASS: stores 25 to address 100.  FAIL: stores the failing test number (x31) to address 104.
main:   addi x1, x0, -7          # x1 = 0xFFFFFFF9  (-7)
        addi x2, x0, 3           # x2 = 3
        addi x4, x0, -1          # x4 = 0xFFFFFFFF  (-1)
        lui  x3, 0x80000         # x3 = 0x80000000  (-2^31)
# --- test 1: div  -7 / 3 = -2   (rounds toward zero, not -3)
        addi x31, x0, 1
        addi x7, x0, -2
        div  x6, x1, x2
        bne  x6, x7, fail
# --- test 2: rem  -7 % 3 = -1   (sign of the dividend)
        addi x31, x0, 2
        rem  x6, x1, x2
        bne  x6, x4, fail
# --- test 3: divu  4294967289 / 3 = 1431655763 = 0x55555553
        addi x31, x0, 3
        lui  x7, 0x55555
        addi x7, x7, 0x553
        divu x6, x1, x2
        bne  x6, x7, fail
# --- test 4: remu  4294967289 % 3 = 0
        addi x31, x0, 4
        remu x6, x1, x2
        bne  x6, x0, fail
# --- test 5..8: divide by zero (no trap in RISC-V)
        addi x31, x0, 5
        div  x6, x1, x0          # -> -1 (0xFFFFFFFF)
        bne  x6, x4, fail
        addi x31, x0, 6
        divu x6, x1, x0          # -> 0xFFFFFFFF
        bne  x6, x4, fail
        addi x31, x0, 7
        rem  x6, x1, x0          # -> dividend = -7
        bne  x6, x1, fail
        addi x31, x0, 8
        remu x6, x1, x0          # -> dividend = 0xFFFFFFF9
        bne  x6, x1, fail
# --- test 9..10: signed overflow  -2^31 / -1
        addi x31, x0, 9
        div  x6, x3, x4          # -> -2^31 (0x80000000)
        bne  x6, x3, fail
        addi x31, x0, 10
        rem  x6, x3, x4          # -> 0
        bne  x6, x0, fail
# --- test 11: divisor written by the instruction RIGHT BEFORE the div
#     (forwarded only in the div's first Execute cycle: the divider must latch it)
        addi x31, x0, 11
        addi x8, x0, 7           # x8 = 7
        addi x5, x0, -3          # x5 = -3 (x5 was 0 -> a non-latching divider sees 7/0 = -1)
        div  x6, x8, x5          # 7 / -3 = -2
        addi x7, x0, -2
        bne  x6, x7, fail
# --- test 12: back-to-back divides, then a multiply that needs the 2nd result
        addi x31, x0, 12
        rem  x10, x8, x5         # 7 % -3 = 1
        divu x11, x3, x2         # 2147483648 / 3 = 715827882 = 0x2AAAAAAA
        mul  x12, x11, x2        # 0x2AAAAAAA * 3 = 0x7FFFFFFE
        lui  x7, 0x80000
        addi x7, x7, -2          # 0x7FFFFFFE
        bne  x12, x7, fail
        addi x7, x0, 1
        bne  x10, x7, fail       # x10 must be 1
# --- final: 100 / 4 = 25
        addi x31, x0, 13
        addi x13, x0, 100
        addi x14, x0, 4
        divu x15, x13, x14       # 25
done:   sw   x15, 100(x0)        # mem[100] = 25 -> "Simulation succeeded"
loop:   beq  x0, x0, loop
fail:   sw   x31, 104(x0)
floop:  beq  x0, x0, floop
