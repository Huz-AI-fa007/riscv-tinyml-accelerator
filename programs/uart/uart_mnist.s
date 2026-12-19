# UART MNIST demo for the Basys 3 SoC: the laptop sends a 28x28 drawing, the board classifies it.
# PC -> board: 0xFF (sync) + 784 bytes x = pixel >> 1 (0..127).   SW15 = 1 use dot4a, 0 plain RV32IM.
# board -> PC: 46 bytes = 'R', digit, out[0..9] (int32 LE), cycles (uint32 LE)  = dmem 0x23E .. 0x26B
# 7-seg: [count tens][count ones][A = dot4a / C = plain CPU][PREDICTED digit]. Hold btnU: time in microseconds.
# LEDs: LED0..9 = predicted digit (one-hot), LED12 = receiving an image, LED13 = mode, LED14 = toggles per image.
# Register plan: x30 = I/O base, x1 = heartbeat, x2 = cycles, x3 = mode, x4 = &x (0x300), x9 = return address,
#   x18 = 7-seg value (normal), x19 = 7-seg value (time), x31 = number of images classified.
# dmem: b1 0x100, b2 0x180, h 0x200, reply 0x23e, out 0x240, x 0x300, W2 0x640, W1 0x1000
        .equ UART_RX, 20
        .equ UART_TX, 24
main:   lui  x30, 0x80000            # x30 = 0x8000_0000 (I/O base)
        addi x1, x0, 0               # heartbeat = 0
        addi x31, x0, 0              # images classified = 0
        addi x18, x0, 0              # 7-seg shows 0000 until the first image
        addi x19, x0, 0
        sw   x0, 0(x30)              # all LEDs off
        sw   x0, UART_RX(x30)        # throw away anything received before we started
# ======== wait for the sync byte 0xFF ========
sync:   jal  x9, getb                # x5 = next byte
        addi x6, x0, 255
        bne  x5, x6, sync            # not 0xFF: keep waiting
start:  lw   x5, 0(x30)              # LED12 = receiving (keep the other LEDs)
        lui  x6, 0x1
        or   x5, x5, x6
        sw   x5, 0(x30)
        addi x4, x0, 0x300           # x4 = &x[0]
        addi x7, x0, 0x610           # x7 = &x[784] (end)
# ======== receive 784 pixels ========
rxpix:  jal  x9, getb
        andi x6, x5, 128
        beq  x6, x0, store           # 0..127: a pixel
        addi x6, x0, 255
        beq  x5, x6, start           # 0xFF in the middle: the PC started a new image
        jal  x0, sync                # other byte >= 0x80: garbage, wait for the next sync
store:  sb   x5, 0(x4)
        addi x4, x4, 1
        bne  x4, x7, rxpix
        addi x4, x0, 0x300           # x4 = &x[0] again, for the network
        lw   x5, 4(x30)              # switches
        srli x3, x5, 15              # x3 = SW15 = mode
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
        addi x31, x31, 1             # one more image classified
# ======== LEDs ========
        addi x5, x0, 1
        sll  x5, x5, x11             # one-hot predicted digit on LED0..9
        xori x1, x1, 1               # toggle heartbeat
        slli x6, x1, 14
        or   x5, x5, x6              # LED14 = heartbeat
        slli x6, x3, 13
        or   x5, x5, x6              # LED13 = mode   (LED12 = 0: receiving finished)
        sw   x5, 0(x30)
# ======== the two 7-seg values: x18 = count | A/C | digit,  x19 = time in us (BCD) ========
        addi x6, x0, 10
        remu x8, x31, x6             # count mod 100 ...
        divu x7, x8, x6              # ... tens
        remu x8, x8, x6              # ... ones
        slli x18, x7, 12
        slli x8, x8, 8
        or   x18, x18, x8
        addi x8, x0, 0xC             # C = plain CPU
        beq  x3, x0, modec
        addi x8, x0, 0xA             # A = accelerator
modec:  slli x8, x8, 4
        or   x18, x18, x8
        or   x18, x18, x11           # predicted digit
        addi x5, x0, 25
        divu x8, x2, x5              # microseconds = cycles / 25 (25 MHz clock)
        addi x19, x0, 0              # BCD result
        addi x13, x0, 0              # shift = 0, 4, 8, 12
        addi x14, x0, 16
bcd:    remu x7, x8, x6              # lowest decimal digit
        divu x8, x8, x6
        sll  x7, x7, x13
        or   x19, x19, x7
        addi x13, x13, 4
        bne  x13, x14, bcd
        sw   x18, 8(x30)             # show the result now
# ======== reply to the PC: 46 bytes from dmem 0x23E ========
        addi x5, x0, 82              # 'R'
        sb   x5, 0x23e(x0)
        sb   x11, 0x23f(x0)          # digit
        sw   x2, 0x268(x0)           # cycles, right after out[9]
        addi x7, x0, 0x23e           # x7 = pointer
        addi x8, x0, 0x26c           # x8 = end (0x26C)
txloop: lbu  x5, 0(x7)
        jal  x9, putb
        addi x7, x7, 1
        bne  x7, x8, txloop
        jal  x0, sync                # wait for the next drawing
# ======== getb: wait for a received byte -> x5 (0..255). Uses x5, x6. Keeps the 7-seg up to date. ========
getb:   lw   x5, 12(x30)             # buttons {D,R,L,U}
        andi x5, x5, 1
        add  x6, x18, x0             # normal view
        beq  x5, x0, gshow
        add  x6, x19, x0             # btnU held: time view
gshow:  sw   x6, 8(x30)
        lw   x5, UART_RX(x30)        # {overrun, valid, data}
        andi x6, x5, 256             # bit 8 = valid
        beq  x6, x0, getb            # nothing yet: poll again
        sw   x0, UART_RX(x30)        # tell the UART we took it (clears valid)
        andi x5, x5, 255             # x5 = the byte
        jalr x0, 0(x9)               # return
# ======== putb: send the byte in x5. Uses x6. ========
putb:   lw   x6, UART_TX(x30)        # bit 0 = busy
        bne  x6, x0, putb            # wait until the transmitter is free
        sw   x5, UART_TX(x30)        # start sending
        jalr x0, 0(x9)
