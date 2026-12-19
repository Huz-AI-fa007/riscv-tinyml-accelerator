# test4a_dot4
# PASS: stores 25 to address 100.  FAIL: stores the failing test number (x31) to address 104.
# Bytes are listed low byte first: [byte0, byte1, byte2, byte3], each a signed int8.
# Tests the custom instruction dot4 rd, rs1, rs2 (opcode custom-0 = 0001011, funct3 = 000).
# rd = rs1.byte0*rs2.byte0 + rs1.byte1*rs2.byte1 + rs1.byte2*rs2.byte2 + rs1.byte3*rs2.byte3
main:
        addi x6, x0, 0                # x6 = 0, so a core without dot4 fails test 1 cleanly
# --- test 1: basic: 1*5 + 2*6 + 3*7 + 4*8 = 70
        addi x31, x0, 1
        lui  x1, 0x04030            # x1 = 0x04030201  [1, 2, 3, 4]
        addi x1, x1, 513
        lui  x2, 0x08070            # x2 = 0x08070605  [5, 6, 7, 8]
        addi x2, x2, 1541
        addi x7, x0, 70             # x7 = 0x00000046  expected 70
        dot4 x6, x1, x2      # x6 = 70
        bne  x6, x7, fail
# --- test 2: mixed signs
        addi x31, x0, 2
        lui  x1, 0xFC040            # x1 = 0xFC03FEFF  [-1, -2, 3, -4]
        addi x1, x1, -257
        lui  x2, 0x28E2F            # x2 = 0x28E2EC0A  [10, -20, -30, 40]
        addi x2, x2, -1014
        addi x7, x0, -220           # x7 = 0xFFFFFF24  expected -220
        dot4 x6, x1, x2      # x6 = -220
        bne  x6, x7, fail
# --- test 3: one negative product must be sign-extended into the sum
        addi x31, x0, 3
        addi x1, x0, 1              # x1 = 0x00000001  [1, 0, 0, 0]
        addi x2, x0, 255            # x2 = 0x000000FF  [-1, 0, 0, 0]
        addi x7, x0, -1             # x7 = 0xFFFFFFFF  expected -1
        dot4 x6, x1, x2      # x6 = -1
        bne  x6, x7, fail
# --- test 4: (-1)*(-1) in every lane = 4  (unsigned bytes would give 260100)
        addi x31, x0, 4
        addi x1, x0, -1             # x1 = 0xFFFFFFFF  [-1, -1, -1, -1]
        addi x2, x0, -1             # x2 = 0xFFFFFFFF  [-1, -1, -1, -1]
        addi x7, x0, 4              # x7 = 0x00000004  expected 4
        dot4 x6, x1, x2      # x6 = 4
        bne  x6, x7, fail
# --- test 5: extremes: -128*127 in every lane
        addi x31, x0, 5
        lui  x1, 0x80808            # x1 = 0x80808080  [-128, -128, -128, -128]
        addi x1, x1, 128
        lui  x2, 0x7F7F8            # x2 = 0x7F7F7F7F  [127, 127, 127, 127]
        addi x2, x2, -129
        lui  x7, 0xFFFF0            # x7 = 0xFFFF0200  expected -65024
        addi x7, x7, 512
        dot4 x6, x1, x2      # x6 = -65024
        bne  x6, x7, fail
# --- test 6: extremes: -128*-128 in every lane = 65536 (needs more than 16 bits)
        addi x31, x0, 6
        lui  x1, 0x80808            # x1 = 0x80808080  [-128, -128, -128, -128]
        addi x1, x1, 128
        lui  x2, 0x80808            # x2 = 0x80808080  [-128, -128, -128, -128]
        addi x2, x2, 128
        lui  x7, 0x00010            # x7 = 0x00010000  expected 65536
        dot4 x6, x1, x2      # x6 = 65536
        bne  x6, x7, fail
# --- test 7: lanes must line up: byte0 of rs1 only meets byte0 of rs2
        addi x31, x0, 7
        addi x1, x0, 1              # x1 = 0x00000001  [1, 0, 0, 0]
        lui  x2, 0x01000            # x2 = 0x01000000  [0, 0, 0, 1]
        addi x7, x0, 0              # x7 = 0x00000000  expected 0
        dot4 x6, x1, x2      # x6 = 0
        bne  x6, x7, fail
# --- test 8: forwarding INTO dot4: rs1 from Memory, rs2 from Writeback
        addi x31, x0, 8
        addi x8, x0, 3                # x8 = [3, 0, 0, 0]
        addi x9, x0, 5                # x9 = [5, 0, 0, 0]
        dot4 x6, x9, x8               # x6 = 15   (x9 from Memory, x8 from Writeback)
        dot4 x7, x6, x6               # x7 = 225  (x6 from Memory = the dot4 result)
        addi x5, x0, 225
        bne  x7, x5, fail
# --- test 9: load-use: lw then dot4 right away (1-cycle stall, then forward from Writeback)
        addi x31, x0, 9
        lui  x1, 0x04030            # x1 = 0x04030201  [1, 2, 3, 4]
        addi x1, x1, 513
        sw   x1, 96(x0)               # mem[96] = x1 (address 96 is ignored by the testbench)
        lw   x2, 96(x0)
        dot4 x6, x2, x2               # 1+4+9+16 = 30
        addi x7, x0, 30
        bne  x6, x7, fail
# --- test 10: rd = x0 must stay 0
        addi x31, x0, 10
        dot4 x0, x2, x2
        bne  x0, x0, fail
        add  x6, x2, x0               # normal ALU result after a dot4 (result mux back to ALU)
        bne  x6, x2, fail
# --- all passed
done:   addi x10, x0, 25
        sw   x10, 100(x0)        # mem[100] = 25 -> "Simulation succeeded"
loop:   beq  x0, x0, loop
fail:   sw   x31, 104(x0)        # address 104 -> "Simulation failed", WriteData = test number
floop:  beq  x0, x0, floop
