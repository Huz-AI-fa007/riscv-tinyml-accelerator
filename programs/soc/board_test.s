# board_test.s  -  first program for the Basys 3 SoC
# Part 1: quick self-test of the core (ALU, shifts, RAM, mul, div, dot4, I/O).
#         PASS -> 7-seg shows 600D ("GOOD").  FAIL -> 7-seg shows BAD<n>, all LEDs on.
# Part 2: endless I/O loop
#         LEDs = switches.  a = SW[15:8], b = SW[7:0]
#         btnU: a*b   btnL: a/b (quot in left 2 digits, rem in right 2)
#         btnR: a+b   btnD: seconds since reset (cycle counter / 25 000 000)
# I/O map: base 0x8000_0000: +0 LED, +4 SW, +8 SEG, +12 BTN, +16 CYCLES

        lui  x10, 0x80000           # x10 = 0x8000_0000  (I/O base)
        sw   x0, 8(x10)             # 7-seg = 0000 while testing
# ---- T1: add with a negative number ----
        addi x20, x0, 1
        addi x5, x0, 100
        addi x6, x0, -7
        add  x7, x5, x6             # 93
        addi x8, x0, 93
        bne  x7, x8, fail
# ---- T2: shifts ----
        addi x20, x0, 2
        slli x7, x5, 4              # 1600
        addi x8, x0, 1600
        bne  x7, x8, fail
        srai x7, x6, 1              # -7 >> 1 = -4
        addi x8, x0, -4
        bne  x7, x8, fail
# ---- T3: block-RAM word + byte access ----
        addi x20, x0, 3
        lui  x11, 0x12345
        addi x11, x11, 0x678        # 0x12345678
        sw   x11, 0x200(x0)
        lw   x12, 0x200(x0)
        bne  x11, x12, fail
        lbu  x12, 0x201(x0)         # 0x56
        addi x8, x0, 0x56
        bne  x12, x8, fail
        sb   x5, 0x203(x0)          # top byte = 100 = 0x64
        lw   x12, 0x200(x0)
        lui  x8, 0x64345
        addi x8, x8, 0x678          # 0x64345678
        bne  x12, x8, fail
# ---- T4: mul ----
        addi x20, x0, 4
        addi x5, x0, 1234
        addi x6, x0, 567
        mul  x7, x5, x6             # 699678 = 0x000AAD1E
        lui  x8, 0xAB
        addi x8, x8, -738           # 0xAB000 - 738 = 699678
        bne  x7, x8, fail
# ---- T5: div / rem (multi-cycle divider) ----
        addi x20, x0, 5
        addi x13, x0, 1000
        div  x9, x7, x13            # 699
        addi x8, x0, 699
        bne  x9, x8, fail
        rem  x9, x7, x13            # 678
        addi x8, x0, 678
        bne  x9, x8, fail
# ---- T6: dot4 / dot4a ----
        addi x20, x0, 6
        lui  x5, 0x01FF0
        addi x5, x5, 0x203          # bytes (3, 2, -1, 1)
        lui  x6, 0x04050
        addi x6, x6, 0x607          # bytes (7, 6, 5, 4)
        dot4  x15, x5, x6           # 21 + 12 - 5 + 4 = 32
        addi x8, x0, 32
        bne  x15, x8, fail
        dot4a x15, x5, x6           # 32 + 32 = 64
        addi x8, x0, 64
        bne  x15, x8, fail
# ---- T7: cycle counter is running ----
        addi x20, x0, 7
        lw   x16, 16(x10)
        lw   x17, 16(x10)
        bgeu x16, x17, fail         # second read must be bigger
# ---- T8: LED register reads back ----
        addi x20, x0, 8
        sw   x11, 0(x10)            # LED = 0x5678 (low 16 bits)
        lw   x12, 0(x10)
        lui  x8, 0x5
        addi x8, x8, 0x678          # 0x5678
        bne  x12, x8, fail
# ---- PASS ----
        lui  x5, 0x6
        addi x5, x5, 0xD            # 0x600D
        sw   x5, 8(x10)
        addi x21, x0, 0             # mode 0: keep showing 600D
        lui  x22, 0x017D8
        addi x22, x22, -1984        # 25 000 000 = 0x017D7840
loop:   lw   x5, 4(x10)             # switches
        sw   x5, 0(x10)             # LEDs = switches
        lw   x6, 12(x10)            # buttons
        beq  x6, x0, keep
        add  x21, x6, x0            # a button is pressed: it becomes the mode
keep:   srli x7, x5, 8              # a = SW[15:8]
        andi x8, x5, 255            # b = SW[7:0]
        addi x9, x0, 1
        beq  x21, x9, m_mul         # btnU
        addi x9, x0, 2
        beq  x21, x9, m_div         # btnL
        addi x9, x0, 4
        beq  x21, x9, m_add         # btnR
        addi x9, x0, 8
        beq  x21, x9, m_sec         # btnD
        beq  x0, x0, loop           # mode 0 or two buttons at once: display unchanged
m_mul:  mul  x12, x7, x8
        beq  x0, x0, show
m_div:  divu x12, x7, x8            # b = 0 gives FF (RISC-V rule: x/0 = all ones)
        remu x13, x7, x8            # b = 0 gives a
        andi x12, x12, 255
        slli x12, x12, 8
        or   x12, x12, x13
        beq  x0, x0, show
m_add:  add  x12, x7, x8
        beq  x0, x0, show
m_sec:  lw   x12, 16(x10)
        divu x12, x12, x22          # seconds since reset
show:   sw   x12, 8(x10)
        beq  x0, x0, loop
# ---- FAIL: show BAD<n>, all LEDs on, stop ----
fail:   lui  x5, 0xC
        addi x5, x5, -1328          # 0xC000 - 0x530 = 0xBAD0
        add  x5, x5, x20
        sw   x5, 8(x10)
        addi x6, x0, -1
        sw   x6, 0(x10)
floop:  beq  x0, x0, floop
