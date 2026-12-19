# test3a_mul: RV32M multiply (mul, mulh, mulhsu, mulhu)
# PASS: stores 25 to address 100.  FAIL: stores the failing test number (x31) to address 104.
# Every check is "bne result, expected, fail" right after the multiply,
# so the multiply result must be FORWARDED from the Memory stage into the branch.
main:   addi x1, x0, -7          # x1 = 0xFFFFFFF9  (-7)
        addi x2, x0, 3           # x2 = 0x00000003
        addi x4, x0, -1          # x4 = 0xFFFFFFFF  (-1)
        lui  x3, 0x80000         # x3 = 0x80000000  (most negative number)
# --- test 1: mul  -7 * 3 = -21
        addi x31, x0, 1
        addi x7, x0, -21         # expected 0xFFFFFFEB
        mul  x6, x1, x2
        bne  x6, x7, fail
# --- test 2: mulh  -7 * 3 = 0xFFFFFFFF_FFFFFFEB -> high = 0xFFFFFFFF
        addi x31, x0, 2
        mulh x6, x1, x2
        bne  x6, x4, fail
# --- test 3: mulhu  0xFFFFFFF9 * 3 = 0x00000002_FFFFFFEB -> high = 2
        addi x31, x0, 3
        addi x7, x0, 2
        mulhu x6, x1, x2
        bne  x6, x7, fail
# --- test 4: mulh  (-7)*(-1) = 7 -> high = 0
        addi x31, x0, 4
        mulh x6, x1, x4
        bne  x6, x0, fail
# --- test 5: mulhsu  (-7) * 4294967295 = 0xFFFFFFF9_00000007 -> high = 0xFFFFFFF9
        addi x31, x0, 5
        mulhsu x6, x1, x4
        bne  x6, x1, fail
# --- test 6: mulhu  4294967289 * 4294967295 = 0xFFFFFFF8_00000007 -> high = 0xFFFFFFF8
        addi x31, x0, 6
        addi x7, x0, -8
        mulhu x6, x1, x4
        bne  x6, x7, fail
# --- test 7: mul  0xFFFFFFF9 * 0xFFFFFFFF -> low = 7
        addi x31, x0, 7
        addi x7, x0, 7
        mul  x6, x1, x4
        bne  x6, x7, fail
# --- test 8: mulh  (-2^31)*(-2^31) = 2^62 = 0x40000000_00000000 -> high = 0x40000000
        addi x31, x0, 8
        lui  x7, 0x40000
        mulh x6, x3, x3
        bne  x6, x7, fail
# --- test 9: mulhsu  (-2^31) * 2^31 = -2^62 = 0xC0000000_00000000 -> high = 0xC0000000
        addi x31, x0, 9
        lui  x7, 0xC0000
        mulhsu x6, x3, x3
        bne  x6, x7, fail
# --- test 10: mul low half of 2^62 = 0
        addi x31, x0, 10
        mul  x6, x3, x3
        bne  x6, x0, fail
# --- test 11: back-to-back dependent multiplies (forwarding INTO the multiplier)
        addi x31, x0, 11
        addi x9, x0, 5           # x9 = 5
        mul  x10, x9, x9         # x10 = 25   (x9 forwarded from Memory)
        mul  x11, x10, x2        # x11 = 75   (x10 forwarded from Memory)
        mul  x0, x11, x11        # writes x0: must be ignored
        addi x7, x0, 75
        bne  x11, x7, fail
        bne  x0, x0, fail
# --- all passed
done:   sw   x10, 100(x0)        # mem[100] = 25 -> "Simulation succeeded"
loop:   beq  x0, x0, loop
fail:   sw   x31, 104(x0)        # address 104 -> "Simulation failed", WriteData = test number
floop:  beq  x0, x0, floop
