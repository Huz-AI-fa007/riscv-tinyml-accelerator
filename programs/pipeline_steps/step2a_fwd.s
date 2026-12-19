# Step 2a test: NOPs only after branches/jumps (2) and after lw (1)
        .text
        .globl _start
_start:
main:   addi x2, x0, 5          # x2 = 5
        addi x3, x0, 12         # x3 = 12
        addi x7, x3, -9         # x7 = 3
        or   x4, x7, x2         # x4 = 7
        and  x5, x3, x4         # x5 = 4
        add  x5, x5, x4         # x5 = 11
        beq  x5, x7, end        # not taken
        nop                     # (padding)
        nop                     # (padding)
        slt  x4, x3, x4         # x4 = 0
        beq  x4, x0, around     # taken
        nop                     # (padding)
        nop                     # (padding)
        addi x5, x0, 0          # must NOT run
around: slt  x4, x7, x2         # x4 = 1
        add  x7, x4, x5         # x7 = 12
        sub  x7, x7, x2         # x7 = 7
        sw   x7, 84(x3)         # mem[96] = 7
        lw   x2, 96(x0)         # x2 = 7
        nop                     # (padding)
        add  x9, x2, x5         # x9 = 18
        jal  x3, end            # x3 = 0x58, jump
        nop                     # (padding)
        nop                     # (padding)
        addi x2, x0, 1          # must NOT run
end:    add  x2, x2, x9         # x2 = 25
        sw   x2, 12(x3)         # mem[100] = 25  (x3 = 0x58, so offset = 100 - 88 = 12)
done:   beq  x2, x2, done       # loop
        nop                     # (padding)
        nop                     # (padding)
