# test4b_dot4a
# PASS: stores 25 to address 100.  FAIL: stores the failing test number (x31) to address 104.
# Bytes are listed low byte first: [byte0, byte1, byte2, byte3], each a signed int8.
# Tests dot4a rd, rs1, rs2 (custom-0, funct3 = 001): rd = rd + dot4(rs1, rs2).
# The old rd is a THIRD source operand: 3rd register-file read port + forwarding path C.
main:
        addi x10, x0, 1000            # x10 = 1000, written long before test 1, so test 1 reads it
                                      # from the 3rd register-file port (no forwarding)
        addi x11, x0, 0               # clear the other registers the tests use
        addi x12, x0, 0
        addi x13, x0, 0
        addi x14, x0, 0
        addi x15, x0, 0
        lui  x1, 0x04030            # x1 = 0x04030201  [1, 2, 3, 4]  (same as test 1 of test4a)
        addi x1, x1, 513
        lui  x2, 0x08070            # x2 = 0x08070605  [5, 6, 7, 8]  -> dot4(x1,x2) = 70
        addi x2, x2, 1541
# --- test 1: accumulate: 1000 + 70 = 1070 (old rd from the register file, port 3)
        addi x31, x0, 1
        dot4a x10, x1, x2             # x10 = 1000 + 70 = 1070
        addi x7, x0, 1070
        bne  x10, x7, fail
# --- test 2: negative accumulator and negative products: -5 + (-220) = -225
        addi x31, x0, 2
        lui  x3, 0xFC040            # x3 = 0xFC03FEFF  [-1, -2, 3, -4]
        addi x3, x3, -257
        lui  x4, 0x28E2F            # x4 = 0x28E2EC0A  [10, -20, -30, 40]
        addi x4, x4, -1014
        addi x11, x0, -5
        dot4a x11, x3, x4             # x11 = -5 + (-220) = -225
        addi x7, x0, -225
        bne  x11, x7, fail
# --- test 3: back-to-back chain: old rd forwarded from Memory (ForwardCE = 10)
        addi x31, x0, 3
        addi x12, x0, 0
        dot4a x12, x1, x2             # 70
        dot4a x12, x1, x2             # 140  (x12 from Memory)
        dot4a x12, x1, x2             # 210  (x12 from Memory)
        dot4a x12, x1, x2             # 280  (x12 from Memory)
        addi x7, x0, 280
        bne  x12, x7, fail
# --- test 4: old rd forwarded from Writeback (ForwardCE = 01)
        addi x31, x0, 4
        addi x13, x0, 30
        addi x5, x0, 0                # one instruction in between
        dot4a x13, x1, x2             # x13 = 30 + 70 = 100  (x13 from Writeback)
        addi x7, x0, 100
        bne  x13, x7, fail
# --- test 5: load-use on the ACCUMULATOR: lw rd, then dot4a rd right away (must stall)
        addi x31, x0, 5
        sw   x13, 96(x0)              # mem[96] = 100
        lw   x14, 96(x0)              # x14 = 100
        dot4a x14, x1, x2             # x14 = 100 + 70 = 170
        addi x7, x0, 170
        bne  x14, x7, fail
# --- test 6: plain dot4 (funct3 = 000) must NOT accumulate
        addi x31, x0, 6
        dot4 x14, x1, x2              # x14 = 70, old value 170 ignored
        addi x7, x0, 70
        bne  x14, x7, fail
# --- test 7: rd = rs1: x15 is both a source vector and the accumulator
        addi x31, x0, 7
        add  x15, x1, x0              # x15 = 0x04030201 = 67305985
        dot4a x15, x15, x2            # x15 = 67305985 + dot4(x15, x2) = 67305985 + 70
        lui  x7, 0x04030            # x7 = 0x04030247  expected 67306055
        addi x7, x7, 583
        bne  x15, x7, fail
# --- test 8: rd = x0 must stay 0
        addi x31, x0, 8
        dot4a x0, x1, x2
        bne  x0, x0, fail
# --- all passed
done:   addi x10, x0, 25
        sw   x10, 100(x0)        # mem[100] = 25 -> "Simulation succeeded"
loop:   beq  x0, x0, loop
fail:   sw   x31, 104(x0)        # address 104 -> "Simulation failed", WriteData = test number
floop:  beq  x0, x0, floop
