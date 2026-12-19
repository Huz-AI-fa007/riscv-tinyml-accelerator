# MNIST 784-32-10 int8 inference, plain RV32IM (lb/lb/mul/add per multiply-accumulate)
# Data (dmem, preloaded by $readmemh): see the memory map in ACCEL_GUIDE section C.2.
# Layer 1: h[j] = clamp((b1[j] + sum W1[j][k]*x[k]) >> 11, 0, 127)   j = 0..31, k = 0..783
# Layer 2: out[i] = b2[i] + sum W2[i][j]*h[j]                          i = 0..9,  j = 0..31
# Then digit = argmax(out). Markers for tb_bench: sw to 0xF0 = start, 0xF4 = layer 1 done, 0xF8 = end, 0xFC = digit.
# PASS: 25 -> address 100.  FAIL: x31 -> address 104 (1..10 = wrong out[x31-1], 11 = wrong digit).
main:   lui  x20, 0x1                # x20 = 0x1000 = &W1[0][0]
        addi x21, x0, 0x100          # x21 = &b1[0]
        addi x22, x0, 0x200          # x22 = &h[0]
        addi x23, x0, 0x220          # x23 = &h[32] (end)
        sw   x0, 0xF0(x0)            # START marker
# ======== layer 1: 32 neurons x 784 inputs ========
l1row:  lw   x10, 0(x21)             # acc = b1[j]
        addi x24, x0, 0x300          # x24 = &x[0]
        addi x25, x0, 0x610          # x25 = &x[784] (end)
l1k:
        lb   x5, 0(x20)        # W byte
        lb   x14, 0(x24)        # x byte
        lb   x6, 1(x20)        # W byte
        lb   x15, 1(x24)        # x byte
        lb   x7, 2(x20)        # W byte
        lb   x16, 2(x24)        # x byte
        lb   x8, 3(x20)        # W byte
        lb   x17, 3(x24)        # x byte
        mul  x26, x5, x14
        mul  x27, x6, x15
        mul  x28, x7, x16
        mul  x29, x8, x17
        add  x10, x10, x26
        add  x10, x10, x27
        add  x10, x10, x28
        add  x10, x10, x29
        lb   x5, 4(x20)        # W byte
        lb   x14, 4(x24)        # x byte
        lb   x6, 5(x20)        # W byte
        lb   x15, 5(x24)        # x byte
        lb   x7, 6(x20)        # W byte
        lb   x16, 6(x24)        # x byte
        lb   x8, 7(x20)        # W byte
        lb   x17, 7(x24)        # x byte
        mul  x26, x5, x14
        mul  x27, x6, x15
        mul  x28, x7, x16
        mul  x29, x8, x17
        add  x10, x10, x26
        add  x10, x10, x27
        add  x10, x10, x28
        add  x10, x10, x29
        lb   x5, 8(x20)        # W byte
        lb   x14, 8(x24)        # x byte
        lb   x6, 9(x20)        # W byte
        lb   x15, 9(x24)        # x byte
        lb   x7, 10(x20)        # W byte
        lb   x16, 10(x24)        # x byte
        lb   x8, 11(x20)        # W byte
        lb   x17, 11(x24)        # x byte
        mul  x26, x5, x14
        mul  x27, x6, x15
        mul  x28, x7, x16
        mul  x29, x8, x17
        add  x10, x10, x26
        add  x10, x10, x27
        add  x10, x10, x28
        add  x10, x10, x29
        lb   x5, 12(x20)        # W byte
        lb   x14, 12(x24)        # x byte
        lb   x6, 13(x20)        # W byte
        lb   x15, 13(x24)        # x byte
        lb   x7, 14(x20)        # W byte
        lb   x16, 14(x24)        # x byte
        lb   x8, 15(x20)        # W byte
        lb   x17, 15(x24)        # x byte
        mul  x26, x5, x14
        mul  x27, x6, x15
        mul  x28, x7, x16
        mul  x29, x8, x17
        add  x10, x10, x26
        add  x10, x10, x27
        add  x10, x10, x28
        add  x10, x10, x29
        addi x20, x20, 16
        addi x24, x24, 16
        bne  x24, x25, l1k           # 49 times per neuron
        srai x10, x10, 11             # requantize: acc >> S1
        bge  x10, x0, l1pos          # ReLU: negative -> 0
        addi x10, x0, 0
l1pos:  addi x11, x0, 127
        blt  x10, x11, l1ok          # saturate at 127
        addi x10, x0, 127
l1ok:   sb   x10, 0(x22)             # h[j] = int8
        addi x21, x21, 4
        addi x22, x22, 1
        bne  x22, x23, l1row
        sw   x0, 0xF4(x0)            # LAYER-1-DONE marker
# ======== layer 2: 10 neurons x 32 inputs ========
        addi x20, x0, 0x640          # x20 = &W2[0][0]
        addi x21, x0, 0x180          # x21 = &b2[0]
        addi x22, x0, 0x240          # x22 = &out[0]
        addi x23, x0, 0x268          # x23 = &out[10] (end)
l2row:  lw   x10, 0(x21)             # acc = b2[i]
        addi x24, x0, 0x200          # x24 = &h[0]
        addi x25, x0, 0x220
l2k:
        lb   x5, 0(x20)        # W byte
        lb   x14, 0(x24)        # x byte
        lb   x6, 1(x20)        # W byte
        lb   x15, 1(x24)        # x byte
        lb   x7, 2(x20)        # W byte
        lb   x16, 2(x24)        # x byte
        lb   x8, 3(x20)        # W byte
        lb   x17, 3(x24)        # x byte
        mul  x26, x5, x14
        mul  x27, x6, x15
        mul  x28, x7, x16
        mul  x29, x8, x17
        add  x10, x10, x26
        add  x10, x10, x27
        add  x10, x10, x28
        add  x10, x10, x29
        lb   x5, 4(x20)        # W byte
        lb   x14, 4(x24)        # x byte
        lb   x6, 5(x20)        # W byte
        lb   x15, 5(x24)        # x byte
        lb   x7, 6(x20)        # W byte
        lb   x16, 6(x24)        # x byte
        lb   x8, 7(x20)        # W byte
        lb   x17, 7(x24)        # x byte
        mul  x26, x5, x14
        mul  x27, x6, x15
        mul  x28, x7, x16
        mul  x29, x8, x17
        add  x10, x10, x26
        add  x10, x10, x27
        add  x10, x10, x28
        add  x10, x10, x29
        lb   x5, 8(x20)        # W byte
        lb   x14, 8(x24)        # x byte
        lb   x6, 9(x20)        # W byte
        lb   x15, 9(x24)        # x byte
        lb   x7, 10(x20)        # W byte
        lb   x16, 10(x24)        # x byte
        lb   x8, 11(x20)        # W byte
        lb   x17, 11(x24)        # x byte
        mul  x26, x5, x14
        mul  x27, x6, x15
        mul  x28, x7, x16
        mul  x29, x8, x17
        add  x10, x10, x26
        add  x10, x10, x27
        add  x10, x10, x28
        add  x10, x10, x29
        lb   x5, 12(x20)        # W byte
        lb   x14, 12(x24)        # x byte
        lb   x6, 13(x20)        # W byte
        lb   x15, 13(x24)        # x byte
        lb   x7, 14(x20)        # W byte
        lb   x16, 14(x24)        # x byte
        lb   x8, 15(x20)        # W byte
        lb   x17, 15(x24)        # x byte
        mul  x26, x5, x14
        mul  x27, x6, x15
        mul  x28, x7, x16
        mul  x29, x8, x17
        add  x10, x10, x26
        add  x10, x10, x27
        add  x10, x10, x28
        add  x10, x10, x29
        addi x20, x20, 16
        addi x24, x24, 16
        bne  x24, x25, l2k           # 2 times per neuron
        sw   x10, 0(x22)             # out[i]
        addi x21, x21, 4
        addi x22, x22, 4
        bne  x22, x23, l2row
# ======== argmax ========
        addi x5, x0, 0x240
        lw   x10, 0(x5)              # best = out[0]
        addi x11, x0, 0              # digit = 0
        addi x12, x0, 1              # i = 1
        addi x13, x0, 10
amax:   addi x5, x5, 4
        lw   x6, 0(x5)
        bge  x10, x6, anext          # keep the first maximum
        add  x10, x6, x0
        add  x11, x12, x0
anext:  addi x12, x12, 1
        bne  x12, x13, amax
        sw   x11, 0xFC(x0)           # DIGIT (testbench prints it)
        sw   x0, 0xF8(x0)            # END marker
# ======== self-check against the Python golden model ========
        addi x5, x0, 0x240           # &out[0]
        addi x6, x0, 0x1C0           # &expected[0]
        addi x31, x0, 1
chk:    lw   x7, 0(x5)
        lw   x8, 0(x6)
        bne  x7, x8, fail
        addi x5, x5, 4
        addi x6, x6, 4
        addi x31, x31, 1
        addi x9, x0, 11
        bne  x31, x9, chk
        lw   x8, 0x1E8(x0)           # expected digit
        bne  x11, x8, fail
done:   addi x10, x0, 25
        sw   x10, 100(x0)
loop:   beq  x0, x0, loop
fail:   sw   x31, 104(x0)
floop:  beq  x0, x0, floop
