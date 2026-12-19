# Step 1 test: two NOPs after EVERY instruction (no hazard unit yet)
        .text
        .globl _start
_start:
main:   addi x2, x0, 5          # x2 = 5
        nop                     # (padding)
        nop                     # (padding)
        addi x3, x0, 12         # x3 = 12
        nop                     # (padding)
        nop                     # (padding)
        addi x7, x3, -9         # x7 = 3
        nop                     # (padding)
        nop                     # (padding)
        or   x4, x7, x2         # x4 = 7
        nop                     # (padding)
        nop                     # (padding)
        and  x5, x3, x4         # x5 = 4
        nop                     # (padding)
        nop                     # (padding)
        add  x5, x5, x4         # x5 = 11
        nop                     # (padding)
        nop                     # (padding)
        beq  x5, x7, end        # not taken
        nop                     # (padding)
        nop                     # (padding)
        slt  x4, x3, x4         # x4 = 0
        nop                     # (padding)
        nop                     # (padding)
        beq  x4, x0, around     # taken
        nop                     # (padding)
        nop                     # (padding)
        addi x5, x0, 0          # must NOT run
        nop                     # (padding)
        nop                     # (padding)
around: slt  x4, x7, x2         # x4 = 1
        nop                     # (padding)
        nop                     # (padding)
        add  x7, x4, x5         # x7 = 12
        nop                     # (padding)
        nop                     # (padding)
        sub  x7, x7, x2         # x7 = 7
        nop                     # (padding)
        nop                     # (padding)
        sw   x7, 84(x3)         # mem[96] = 7
        nop                     # (padding)
        nop                     # (padding)
        lw   x2, 96(x0)         # x2 = 7
        nop                     # (padding)
        nop                     # (padding)
        add  x9, x2, x5         # x9 = 18
        nop                     # (padding)
        nop                     # (padding)
        jal  x3, end            # x3 = 0xC4, jump
        nop                     # (padding)
        nop                     # (padding)
        addi x2, x0, 1          # must NOT run
        nop                     # (padding)
        nop                     # (padding)
end:    add  x2, x2, x9         # x2 = 25
        nop                     # (padding)
        nop                     # (padding)
        sw   x2, -96(x3)        # mem[100] = 25  (x3 = 0xC4, so offset = 100 - 196 = -96)
        nop                     # (padding)
        nop                     # (padding)
done:   beq  x2, x2, done       # loop
        nop                     # (padding)
        nop                     # (padding)
