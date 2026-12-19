# ===================================================================
# test2_branch_jump.s - RV32I test 2: bne/blt/bge/bltu/bgeu taken AND
#                       not taken (signed vs unsigned, equal operands),
#                       a backward-branch loop, JAL forward and
#                       backward, JALR with an odd target address.
#                       (beq is already covered by the book's test.)
# Pass: x31 = 25 is stored to address 100 -> "Simulation succeeded"
# Fail: jumps to `fail`, which stores the TEST NUMBER in x31 (1..18)
#       to address 100 -> "Simulation failed"; WriteData = which test.
# ===================================================================
        .text
        .globl _start
_start:
        addi  x1, x0, -16         # x1 = 0xFFFFFFF0 (negative signed, huge unsigned)
        addi  x2, x0, 3           # x2 = 3
        addi  x3, x0, 3           # x3 = 3 (equal to x2)
# ---- tests 1-7: branch must be TAKEN (jump over `j fail`) ----------
        addi  x31, x0, 1
        bne   x1, x2, T2          # -16 != 3            -> taken
        j     fail
T2:     addi  x31, x0, 2
        blt   x1, x2, T3          # -16 < 3 (signed)    -> taken
        j     fail
T3:     addi  x31, x0, 3
        bge   x2, x1, T4          # 3 >= -16 (signed)   -> taken
        j     fail
T4:     addi  x31, x0, 4
        bge   x2, x3, T5          # 3 >= 3 (equal)      -> taken
        j     fail
T5:     addi  x31, x0, 5
        bltu  x2, x1, T6          # 3 <u 0xFFFFFFF0     -> taken
        j     fail
T6:     addi  x31, x0, 6
        bgeu  x1, x2, T7          # 0xFFFFFFF0 >=u 3    -> taken
        j     fail
T7:     addi  x31, x0, 7
        bgeu  x2, x3, T8          # 3 >=u 3 (equal)     -> taken
        j     fail
# ---- tests 8-13: branch must NOT be taken (fall through) ----------
T8:     addi  x31, x0, 8
        bne   x2, x3, fail        # 3 != 3              -> not taken
        addi  x31, x0, 9
        blt   x2, x1, fail        # 3 < -16 (signed)    -> not taken
        addi  x31, x0, 10
        blt   x2, x3, fail        # 3 < 3               -> not taken
        addi  x31, x0, 11
        bge   x1, x2, fail        # -16 >= 3            -> not taken
        addi  x31, x0, 12
        bltu  x1, x2, fail        # 0xFFFFFFF0 <u 3     -> not taken
        addi  x31, x0, 13
        bgeu  x2, x1, fail        # 3 >=u 0xFFFFFFF0    -> not taken
# ---- test 14: backward branch, loop runs exactly 3 times -----------
        addi  x31, x0, 14
        addi  x4, x0, 3           # loop counter
        addi  x5, x0, 0           # iterations done
loop:   addi  x5, x5, 1
        addi  x4, x4, -1
        bne   x4, x0, loop        # negative B-type offset
        bne   x5, x2, fail        # x5 must be 3 (= x2)
# ---- tests 15-17: JAL forward, then JAL backward --------------------
        addi  x31, x0, 15
        jal   x7, fwd             # x7 = address of next line; skip it
fwd_link:
        j     fail
back:   addi  x31, x0, 17         # reached only by the backward jal
        j     jr_test
fwd:    addi  x8, x0, %lo(fwd_link)
        bne   x7, x8, fail        # jal link must be PC+4
        addi  x31, x0, 16
        jal   x9, back            # negative J-type offset
back_link:
jr_test:
        addi  x8, x0, %lo(back_link)
        bne   x9, x8, fail        # backward jal's link = its PC+4
# ---- test 18: JALR to an odd address, bit 0 must be cleared --------
        addi  x31, x0, 18
        jalr  x10, 49(x7)         # x7+49 = jr_target+1 (ODD) -> bit 0 cleared
jr_link:
        j     fail
jr_target:
        auipc x11, 0              # x11 = PC here; must be EVEN (bit 0 cleared)
        addi  x8, x0, %lo(jr_target)
        bne   x11, x8, fail       # an odd PC would show up here
        addi  x8, x0, %lo(jr_link)
        bne   x10, x8, fail       # jalr link = its PC+4
# ---- everything passed ----------------------------------------------
        addi  x31, x0, 25
fail:   sw    x31, 100(x0)        # 25 = pass, 1..18 = number of the failed test
