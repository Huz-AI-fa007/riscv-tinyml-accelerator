# ===================================================================
# test1_alu_mem.s  -  RV32I test 1: ALU, shifts, compares, LUI/AUIPC,
#                     byte/halfword loads and stores
# Pass: final  sw x31,100(x0)  stores 25 -> "Simulation succeeded"
# Fail: it stores (25 + error) instead  -> "Simulation failed"
# Every result lands in its own register (x4..x26) so you can find a
# wrong one in the waveform; x31 is the running sum (the signature).
# ===================================================================
        .text
        .globl _start
_start:
# ---- operands ----------------------------------------------------
        addi  x1,  x0, -1000      # x1 = 0xFFFFFC18 (negative)
        addi  x2,  x0, 3          # x2 = 3
        addi  x3,  x0, 69         # x3 = 0x45: low 5 bits = 5 (shamt mask test)
# ---- logic / shifts / compares -----------------------------------
        xor   x4,  x1, x2
        xori  x5,  x1, -256       # imm sign-extends to 0xFFFFFF00
        sll   x6,  x1, x3         # shift by x3[4:0] = 5
        slli  x7,  x1, 12
        srl   x8,  x1, x3         # logical: zeros in from the left
        srli  x9,  x1, 28
        sra   x10, x1, x3         # arithmetic: sign bit copied in
        srai  x11, x1, 2
        slt   x12, x1, x2         # -1000 < 3 signed       -> 1
        sltu  x13, x2, x1         # 3 < 0xFFFFFC18 unsigned -> 1 (signed would say 0)
        sltiu x14, x2, -1         # 3 < 0xFFFFFFFF unsigned -> 1
        slti  x15, x1, -999       # -1000 < -999            -> 1
# ---- upper immediates ---------------------------------------------
        lui   x16, 0x80001        # 0x80001000
        auipc x17, 0x12345        # PC + 0x12345000
        slt   x26, x16, x17       # 0x80001000 < 0x12345040 signed -> 1
                                  # (the subtraction overflows: tests slt's overflow fix)
# ---- memory: build a word, store it, read pieces back -------------
        lui   x18, 0x12F48
        addi  x18, x18, 0x085     # x18 = 0x12F48085
        sw    x18, 96(x0)         # mem[96..99] = 85 80 F4 12
        lb    x19, 97(x0)         # byte 0x80 -> sign-extend
        lbu   x20, 98(x0)         # byte 0xF4 -> zero-extend
        lb    x21, 99(x0)         # byte 0x12 -> positive
        lh    x22, 96(x0)         # half 0x8085 -> sign-extend
        lhu   x23, 96(x0)         # half 0x8085 -> zero-extend
        lh    x24, 98(x0)         # upper half 0x12F4
        sh    x1,  96(x0)         # low half <- 0xFC18, upper half must stay
        sb    x18, 96(x0)         # byte 0 <- 0x85, bytes 1..3 must stay
        lw    x25, 96(x0)         # expect 0x12F4FC85
# ---- signature: x31 = x4 + x5 + ... + x26 (except x18) -------------------------
        add   x31, x4,  x5
        add   x31, x31, x6
        add   x31, x31, x7
        add   x31, x31, x8
        add   x31, x31, x9
        add   x31, x31, x10
        add   x31, x31, x11
        add   x31, x31, x12
        add   x31, x31, x13
        add   x31, x31, x14
        add   x31, x31, x15
        add   x31, x31, x16
        add   x31, x31, x17
        add   x31, x31, x19
        add   x31, x31, x20
        add   x31, x31, x21
        add   x31, x31, x22
        add   x31, x31, x23
        add   x31, x31, x24
        add   x31, x31, x25
        add   x31, x31, x26
# ---- compare with the expected sum, turn it into 25 ----------------
        .include "sig1.inc"
        lui   x30, %hi(SIG)
        addi  x30, x30, %lo(SIG)  # x30 = expected signature
        sub   x31, x31, x30       # 0 if every result was right
        addi  x31, x31, 25        # 25 if every result was right
        sw    x31, 100(x0)        # testbench checks this store
done:   beq   x0, x0, done        # never reached (tb stops on the store)
