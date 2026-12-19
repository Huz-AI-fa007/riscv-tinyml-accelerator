// Minimal test environment for a bare RV32IM core WITHOUT CSRs, traps or privilege modes.
// Replaces riscv-tests' env/p/riscv_test.h. Pass/fail is reported with ONE store to TOHOST:
//   pass: 1      fail: (test number << 1) | 1     (same encoding as the official tohost)
#ifndef _ENV_BARE_RV32_H
#define _ENV_BARE_RV32_H

#define TOHOST 0x7F0

#define RVTEST_RV64U .macro init; .endm
#define RVTEST_RV32U .macro init; .endm
#define RVTEST_RV64UF RVTEST_RV64U
#define RVTEST_RV32UF RVTEST_RV32U

#define TESTNUM gp

// zero every register, like the official reset_vector does
#define RVTEST_CODE_BEGIN                                               \
        .section .text.init;                                            \
        .align  2;                                                      \
        .globl _start;                                                  \
_start:                                                                 \
        li x1, 0;  li x2, 0;  li x3, 0;  li x4, 0;  li x5, 0;           \
        li x6, 0;  li x7, 0;  li x8, 0;  li x9, 0;  li x10, 0;          \
        li x11, 0; li x12, 0; li x13, 0; li x14, 0; li x15, 0;          \
        li x16, 0; li x17, 0; li x18, 0; li x19, 0; li x20, 0;          \
        li x21, 0; li x22, 0; li x23, 0; li x24, 0; li x25, 0;          \
        li x26, 0; li x27, 0; li x28, 0; li x29, 0; li x30, 0;          \
        li x31, 0;                                                      \
        init;

#define RVTEST_CODE_END                                                 \
1:      j 1b;

#define RVTEST_PASS                                                     \
        fence;                                                          \
        li   x31, 1;                                                    \
        sw   x31, TOHOST(x0);                                           \
1:      j 1b;

#define RVTEST_FAIL                                                     \
        fence;                                                          \
        slli x31, TESTNUM, 1;                                           \
        ori  x31, x31, 1;                                               \
        sw   x31, TOHOST(x0);                                           \
1:      j 1b;

#define EXTRA_DATA
#define RVTEST_DATA_BEGIN EXTRA_DATA .align 4;
#define RVTEST_DATA_END
#endif
