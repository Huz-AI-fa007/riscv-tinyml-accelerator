# On-board MNIST demo for the Basys 3 SoC (Stage 4a: stored test images).
# SW[4:0] = image number 0..19 (record k holds a handwritten digit k/2), SW15 = 1 use dot4a, 0 plain RV32IM.
# 7-seg: [image tens][image ones][true label][PREDICTED digit]. Hold btnU: inference time in microseconds (decimal).
# LEDs: LED0..9 = predicted digit (one-hot), LED13 = mode (SW15), LED14 = toggles after every inference,
#       LED15 = all 10 outputs match the Python model bit for bit.
# Register plan: x30 = I/O base, x1 = heartbeat, x2 = start/elapsed cycles, x3 = mode, x4 = &record, x18 = image no.
# dmem (64 KB): b1 0x100, b2 0x180, h 0x200, out 0x240, W2 0x640, W1 0x1000, records 0x8000 + n*828
#   record = x[784 bytes] | expected out[10 words] at +784 | label word at +824
main:   lui  x30, 0x80000            # x30 = 0x8000_0000 (I/O base)
        addi x1, x0, 0               # heartbeat = 0
loop:   lw   x31, 4(x30)             # x31 = switches
        srli x3, x31, 15             # x3 = SW15 = mode
        andi x18, x31, 31            # SW[4:0]
        addi x5, x0, 20
        remu x18, x18, x5            # image number 0..19 (20..31 wrap around)
        addi x5, x0, 828
        mul  x4, x18, x5             # offset = n * 828
        lui  x5, 0x8                 # 0x8000 = first record
        add  x4, x4, x5              # x4 = &record[n]
        lw   x2, 16(x30)             # t0 = CYCLES
        bne  x3, x0, acc             # SW15 = 1 -> accelerator version
# ======== plain RV32IM (lb, lb, mul, add) ========
sw_:   lui  x20, 0x1                # x20 = &W1[0][0] = 0x1000
        addi x21, x0, 0x100          # x21 = &b1[0]
        addi x22, x0, 0x200          # x22 = &h[0]
        addi x23, x0, 0x220          # x23 = &h[32] (end)
sw_r1:  lw   x10, 0(x21)             # acc = b1[j]
        add  x24, x4, x0             # x24 = &x[0] of the chosen image
        addi x25, x4, 784            # x25 = &x[784] (end)
sw_k1:
        lb   x5, 0(x20)
        lb   x14, 0(x24)
        lb   x6, 1(x20)
        lb   x15, 1(x24)
        lb   x7, 2(x20)
        lb   x16, 2(x24)
        lb   x8, 3(x20)
        lb   x17, 3(x24)
        mul  x26, x5, x14
        mul  x27, x6, x15
        mul  x28, x7, x16
        mul  x29, x8, x17
        add  x10, x10, x26
        add  x10, x10, x27
        add  x10, x10, x28
        add  x10, x10, x29
        lb   x5, 4(x20)
        lb   x14, 4(x24)
        lb   x6, 5(x20)
        lb   x15, 5(x24)
        lb   x7, 6(x20)
        lb   x16, 6(x24)
        lb   x8, 7(x20)
        lb   x17, 7(x24)
        mul  x26, x5, x14
        mul  x27, x6, x15
        mul  x28, x7, x16
        mul  x29, x8, x17
        add  x10, x10, x26
        add  x10, x10, x27
        add  x10, x10, x28
        add  x10, x10, x29
        lb   x5, 8(x20)
        lb   x14, 8(x24)
        lb   x6, 9(x20)
        lb   x15, 9(x24)
        lb   x7, 10(x20)
        lb   x16, 10(x24)
        lb   x8, 11(x20)
        lb   x17, 11(x24)
        mul  x26, x5, x14
        mul  x27, x6, x15
        mul  x28, x7, x16
        mul  x29, x8, x17
        add  x10, x10, x26
        add  x10, x10, x27
        add  x10, x10, x28
        add  x10, x10, x29
        lb   x5, 12(x20)
        lb   x14, 12(x24)
        lb   x6, 13(x20)
        lb   x15, 13(x24)
        lb   x7, 14(x20)
        lb   x16, 14(x24)
        lb   x8, 15(x20)
        lb   x17, 15(x24)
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
        bne  x24, x25, sw_k1          # 49 times per neuron
        srai x10, x10, 11             # requantize: acc >> S1
        bge  x10, x0, sw_pos          # ReLU: negative -> 0
        addi x10, x0, 0
sw_pos: addi x11, x0, 127
        blt  x10, x11, sw_ok          # saturate at 127
        addi x10, x0, 127
sw_ok:  sb   x10, 0(x22)             # h[j] = int8
        addi x21, x21, 4
        addi x22, x22, 1
        bne  x22, x23, sw_r1
        addi x20, x0, 0x640          # x20 = &W2[0][0]
        addi x21, x0, 0x180          # x21 = &b2[0]
        addi x22, x0, 0x240          # x22 = &out[0]
        addi x23, x0, 0x268          # x23 = &out[10] (end)
sw_r2:  lw   x10, 0(x21)             # acc = b2[i]
        addi x24, x0, 0x200          # x24 = &h[0]
        addi x25, x0, 0x220
sw_k2:
        lb   x5, 0(x20)
        lb   x14, 0(x24)
        lb   x6, 1(x20)
        lb   x15, 1(x24)
        lb   x7, 2(x20)
        lb   x16, 2(x24)
        lb   x8, 3(x20)
        lb   x17, 3(x24)
        mul  x26, x5, x14
        mul  x27, x6, x15
        mul  x28, x7, x16
        mul  x29, x8, x17
        add  x10, x10, x26
        add  x10, x10, x27
        add  x10, x10, x28
        add  x10, x10, x29
        lb   x5, 4(x20)
        lb   x14, 4(x24)
        lb   x6, 5(x20)
        lb   x15, 5(x24)
        lb   x7, 6(x20)
        lb   x16, 6(x24)
        lb   x8, 7(x20)
        lb   x17, 7(x24)
        mul  x26, x5, x14
        mul  x27, x6, x15
        mul  x28, x7, x16
        mul  x29, x8, x17
        add  x10, x10, x26
        add  x10, x10, x27
        add  x10, x10, x28
        add  x10, x10, x29
        lb   x5, 8(x20)
        lb   x14, 8(x24)
        lb   x6, 9(x20)
        lb   x15, 9(x24)
        lb   x7, 10(x20)
        lb   x16, 10(x24)
        lb   x8, 11(x20)
        lb   x17, 11(x24)
        mul  x26, x5, x14
        mul  x27, x6, x15
        mul  x28, x7, x16
        mul  x29, x8, x17
        add  x10, x10, x26
        add  x10, x10, x27
        add  x10, x10, x28
        add  x10, x10, x29
        lb   x5, 12(x20)
        lb   x14, 12(x24)
        lb   x6, 13(x20)
        lb   x15, 13(x24)
        lb   x7, 14(x20)
        lb   x16, 14(x24)
        lb   x8, 15(x20)
        lb   x17, 15(x24)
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
        bne  x24, x25, sw_k2          # 2 times per neuron
        sw   x10, 0(x22)             # out[i]
        addi x21, x21, 4
        addi x22, x22, 4
        bne  x22, x23, sw_r2
        jal  x0, argmax
# ======== dot4a accelerator ========
acc:   lui  x20, 0x1                # x20 = &W1[0][0] = 0x1000
        addi x21, x0, 0x100          # x21 = &b1[0]
        addi x22, x0, 0x200          # x22 = &h[0]
        addi x23, x0, 0x220          # x23 = &h[32] (end)
accr1:  lw   x10, 0(x21)             # acc = b1[j]
        add  x24, x4, x0             # x24 = &x[0] of the chosen image
        addi x25, x4, 784            # x25 = &x[784] (end)
acck1:
        lw   x5, 0(x20)         # 4 weights
        lw   x14, 0(x24)         # 4 inputs
        lw   x6, 4(x20)         # 4 weights
        lw   x15, 4(x24)         # 4 inputs
        lw   x7, 8(x20)         # 4 weights
        lw   x16, 8(x24)         # 4 inputs
        lw   x8, 12(x20)         # 4 weights
        lw   x17, 12(x24)         # 4 inputs
        dot4a x10, x5, x14         # x10 += 4 MACs
        dot4a x10, x6, x15         # x10 += 4 MACs
        dot4a x10, x7, x16         # x10 += 4 MACs
        dot4a x10, x8, x17         # x10 += 4 MACs
        addi x20, x20, 16
        addi x24, x24, 16
        bne  x24, x25, acck1          # 49 times per neuron
        srai x10, x10, 11             # requantize: acc >> S1
        bge  x10, x0, accpos          # ReLU: negative -> 0
        addi x10, x0, 0
accpos: addi x11, x0, 127
        blt  x10, x11, accok          # saturate at 127
        addi x10, x0, 127
accok:  sb   x10, 0(x22)             # h[j] = int8
        addi x21, x21, 4
        addi x22, x22, 1
        bne  x22, x23, accr1
        addi x20, x0, 0x640          # x20 = &W2[0][0]
        addi x21, x0, 0x180          # x21 = &b2[0]
        addi x22, x0, 0x240          # x22 = &out[0]
        addi x23, x0, 0x268          # x23 = &out[10] (end)
accr2:  lw   x10, 0(x21)             # acc = b2[i]
        addi x24, x0, 0x200          # x24 = &h[0]
        addi x25, x0, 0x220
acck2:
        lw   x5, 0(x20)         # 4 weights
        lw   x14, 0(x24)         # 4 inputs
        lw   x6, 4(x20)         # 4 weights
        lw   x15, 4(x24)         # 4 inputs
        lw   x7, 8(x20)         # 4 weights
        lw   x16, 8(x24)         # 4 inputs
        lw   x8, 12(x20)         # 4 weights
        lw   x17, 12(x24)         # 4 inputs
        dot4a x10, x5, x14         # x10 += 4 MACs
        dot4a x10, x6, x15         # x10 += 4 MACs
        dot4a x10, x7, x16         # x10 += 4 MACs
        dot4a x10, x8, x17         # x10 += 4 MACs
        addi x20, x20, 16
        addi x24, x24, 16
        bne  x24, x25, acck2          # 2 times per neuron
        sw   x10, 0(x22)             # out[i]
        addi x21, x21, 4
        addi x22, x22, 4
        bne  x22, x23, accr2
        jal  x0, argmax
# ======== argmax ========
argmax: addi x5, x0, 0x240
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
        lw   x5, 16(x30)             # t1 = CYCLES
        sub  x2, x5, x2              # x2 = cycles for this inference
# ======== compare out[0..9] with the Python model (stored in the record) ========
        addi x5, x0, 0x240           # &out[0]
        addi x6, x4, 784             # &expected[0]
        addi x7, x0, 1               # ok = 1
        addi x12, x0, 10
chk:    lw   x8, 0(x5)
        lw   x13, 0(x6)
        beq  x8, x13, chkok
        addi x7, x0, 0               # mismatch -> ok = 0
chkok:  addi x5, x5, 4
        addi x6, x6, 4
        addi x12, x12, -1
        bne  x12, x0, chk
# ======== LEDs ========
        addi x5, x0, 1
        sll  x5, x5, x11             # one-hot predicted digit on LED0..9
        slli x6, x7, 15
        or   x5, x5, x6              # LED15 = ok
        xori x1, x1, 1               # toggle heartbeat
        slli x6, x1, 14
        or   x5, x5, x6              # LED14 = heartbeat
        slli x6, x3, 13
        or   x5, x5, x6              # LED13 = mode
        sw   x5, 0(x30)
# ======== 7-segment ========
        addi x6, x0, 10
        lw   x5, 12(x30)             # buttons {D,R,L,U}
        andi x5, x5, 1
        bne  x5, x0, showt           # btnU held -> show the time
        divu x7, x18, x6             # image tens
        remu x8, x18, x6             # image ones
        slli x12, x7, 12
        slli x8, x8, 8
        or   x12, x12, x8
        lw   x8, 824(x4)             # true label
        slli x8, x8, 4
        or   x12, x12, x8
        or   x12, x12, x11           # predicted digit
        jal  x0, seg
showt:  addi x5, x0, 25
        divu x8, x2, x5              # microseconds = cycles / 25 (25 MHz clock)
        addi x12, x0, 0              # BCD result
        addi x13, x0, 0              # shift = 0, 4, 8, 12
        addi x14, x0, 16
bcd:    remu x7, x8, x6              # lowest decimal digit
        divu x8, x8, x6
        sll  x7, x7, x13
        or   x12, x12, x7
        addi x13, x13, 4
        bne  x13, x14, bcd
seg:    sw   x12, 8(x30)             # 7-seg
        jal  x0, loop
