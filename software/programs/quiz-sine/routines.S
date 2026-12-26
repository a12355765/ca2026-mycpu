// SPDX-License-Identifier: MIT
    .text

.macro MUL8X8_PAIR d1, d2, x1, x2, y, base, t1, t2, t3, t4
    add     \t1, \x1, \y
    sub     \t2, \x1, \y
    add     \t3, \x2, \y
    sub     \t4, \x2, \y
    slli    \t1, \t1, 1
    slli    \t2, \t2, 1
    slli    \t3, \t3, 1
    slli    \t4, \t4, 1
    add     \t1, \base, \t1
    add     \t2, \base, \t2
    add     \t3, \base, \t3
    add     \t4, \base, \t4
    lhu     \t1, 0(\t1)
    lhu     \t2, 0(\t2)
    lhu     \t3, 0(\t3)
    lhu     \t4, 0(\t4)
    sub     \d1, \t1, \t2
    sub     \d2, \t3, \t4
.endm

    .globl quiz_f32_to_bf16
    .type quiz_f32_to_bf16, @function
quiz_f32_to_bf16:               # a0 = BF16 pattern of binary32 a0 (RNE, no NaN)
    srli    t0, a0, 16
    lui     t1, 8               # 0x8000
    andi    t0, t0, 1
    addi    t1, t1, -1          # 0x7FFF
    add     t0, t0, t1
    add     a0, a0, t0
    srli    a0, a0, 16
    ret
    .size quiz_f32_to_bf16, .-quiz_f32_to_bf16

    .globl quiz_fold
    .type quiz_fold, @function
quiz_fold:                      # a0 = r (0..1024), a1 = neg (0..1)
    srli    a1, a0, 11
    andi    t0, a0, 1024
    andi    a0, a0, 2047
    andi    a1, a1, 1
    beqz    t0, 1f
    addi    t0, t0, 1024
    sub     a0, t0, a0
1:
    ret
    .size quiz_fold, .-quiz_fold

# Internal 16x16 unsigned multiply: a0 = a0 * a1 (0 <= a0, a1 <= 65535), t6 = .Lqsq_zero, returns via jr t5.
# Preserves a4, a5, t6, ra, sp, s0..s11.
.Lmul16u_qsq:
    andi    a2, a0, 0xFF        # a0_b
    srli    a3, a0, 8           # a1_b
    andi    a6, a1, 0xFF        # b0
    srli    a7, a1, 8           # b1
    MUL8X8_PAIR a0, t2, a2, a3, a6, t6, t0, t1, t2, t3
    slli    t2, t2, 8
    add     a0, a0, t2
    beqz    a7, 1f
    MUL8X8_PAIR t0, t2, a2, a3, a7, t6, t0, t1, t2, t3
    slli    t0, t0, 8
    slli    t2, t2, 16
    add     a0, a0, t0
    add     a0, a0, t2
1:
    jr      t5

    .globl quiz_mulq15
    .type quiz_mulq15, @function
quiz_mulq15:                    # a0 = (a0 * a1) >> 15 (unsigned, product < 2^32)
    or      t0, a0, a1
    lui     t6, %hi(.Lqsq_zero)
    srli    t0, t0, 16
    addi    t6, t6, %lo(.Lqsq_zero)
    bnez    t0, .Lmq_wide
    bgeu    a0, a1, 1f
    mv      t0, a0
    mv      a0, a1
    mv      a1, t0
1:
    andi    a2, a0, 0xFF
    srli    a3, a0, 8
    andi    a6, a1, 0xFF
    srli    a7, a1, 8
    MUL8X8_PAIR a0, t2, a2, a3, a6, t6, t0, t1, t2, t3
    slli    t2, t2, 8
    add     a0, a0, t2
    beqz    a7, .Lmq_shift
    MUL8X8_PAIR t0, t2, a2, a3, a7, t6, t0, t1, t2, t3
    slli    t0, t0, 8
    slli    t2, t2, 16
    add     a0, a0, t0
    add     a0, a0, t2
.Lmq_shift:
    srli    a0, a0, 15
    ret

.Lmq_wide:                      # 32x32 fallback (product < 2^32)
    beqz    a1, .Lmq_zero
    beqz    a0, .Lmq_zero
    bgeu    a0, a1, 2f
    mv      t0, a0
    mv      a0, a1
    mv      a1, t0
2:
    andi    a2, a0, 0xFF
    srli    a3, a0, 8
    srli    a4, a0, 16
    srli    a5, a0, 24
    andi    a3, a3, 0xFF
    andi    a4, a4, 0xFF
    andi    a7, a1, 0xFF
    mv      a6, a1
    MUL8X8_PAIR a0, t2, a2, a3, a7, t6, t0, t1, t2, t3
    slli    t2, t2, 8
    srli    a6, a6, 8
    add     a0, a0, t2
    MUL8X8_PAIR t0, t2, a4, a5, a7, t6, t0, t1, t2, t3
    slli    t0, t0, 16
    slli    t2, t2, 24
    add     a0, a0, t0
    add     a0, a0, t2
    beqz    a6, .Lmq_shift
    andi    a7, a6, 0xFF
    srli    a6, a6, 8
    MUL8X8_PAIR t0, t2, a2, a3, a7, t6, t0, t1, t2, t3
    slli    t0, t0, 8
    slli    t2, t2, 16
    add     a0, a0, t0
    add     a0, a0, t2
    add     t0, a4, a7
    sub     t1, a4, a7
    slli    t0, t0, 1
    slli    t1, t1, 1
    add     t0, t6, t0
    add     t1, t6, t1
    lhu     t0, 0(t0)
    lhu     t1, 0(t1)
    beqz    a6, .Lmq_w_end
    sub     t0, t0, t1
    slli    t0, t0, 24
    add     a0, a0, t0
    andi    a7, a6, 0xFF
    srli    a6, a6, 8
    MUL8X8_PAIR t0, t2, a2, a3, a7, t6, t0, t1, t2, t3
    slli    t0, t0, 16
    slli    t2, t2, 24
    add     a0, a0, t0
    add     a0, a0, t2
    beqz    a6, .Lmq_shift
    add     t0, a2, a6
    sub     t1, a2, a6
    slli    t0, t0, 1
    slli    t1, t1, 1
    add     t0, t6, t0
    add     t1, t6, t1
    lhu     t0, 0(t0)
    lhu     t1, 0(t1)
.Lmq_w_end:
    sub     t0, t0, t1
    slli    t0, t0, 24
    add     a0, a0, t0
    srli    a0, a0, 15
    ret
.Lmq_zero:
    li      a0, 0
    ret
    .size quiz_mulq15, .-quiz_mulq15

    .globl quiz_sinq
    .type quiz_sinq, @function
quiz_sinq:                      # a0 = P(x / 1024) in Q15, x = a0 (0..1024)
    lui     t6, %hi(.Lqsq_zero)
    mv      a4, a0              # x (0..1024)
    andi    a2, a0, 0xFF        # x0
    srli    a3, a0, 8           # x1 (0..4)
    addi    t6, t6, %lo(.Lqsq_zero)

    # x * x = x0^2 + (2*x0*x1)<<8 + (x1^2)<<16; note qsq[2*v] == v^2
    slli    t0, a2, 2           # byte offset for 2*x0
    slli    t1, a3, 2           # byte offset for 2*x1
    add     t0, t6, t0
    add     t1, t6, t1
    lhu     a0, 0(t0)           # x0^2
    lhu     t4, 0(t1)           # x1^2
    beqz    a3, .Lsq_u2
    add     t0, a2, a3
    sub     t1, a2, a3
    slli    t0, t0, 1
    slli    t1, t1, 1
    add     t0, t6, t0
    add     t1, t6, t1
    lhu     t0, 0(t0)
    lhu     t1, 0(t1)
    slli    t4, t4, 16
    add     a0, a0, t4
    sub     t0, t0, t1          # x0 * x1
    slli    t0, t0, 9           # (2 * x0 * x1) << 8
    add     a0, a0, t0
.Lsq_u2:
    srli    a5, a0, 5           # u2 = (x * x) >> 5 (0..32768)

    # C * u2 where C = 2269 = 2048 + 256 - 32 - 4 + 1
    slli    t0, a5, 11
    slli    t1, a5, 8
    slli    t2, a5, 5
    slli    t3, a5, 2
    add     t0, t0, t1
    sub     t0, t0, t2
    sub     t0, t0, t3
    add     t0, t0, a5
    srli    t0, t0, 15
    li      t1, 20922           # B = 20922
    sub     a0, t1, t0          # t = B - ((C * u2) >> 15)

    mv      a1, a5              # u2 (0..32768)
    jal     t5, .Lmul16u_qsq    # t * u2
    srli    t0, a0, 15
    li      t1, 51421           # A = 51421
    sub     a0, t1, t0          # t = A - ((u2 * t) >> 15)

    mv      a1, a4              # x (0..1024)
    jal     t5, .Lmul16u_qsq    # t * x
    srli    a0, a0, 10          # ((x << 5) * t) >> 15 = (x * t) >> 10
    ret
    .size quiz_sinq, .-quiz_sinq

    .section .rodata
    .balign 4
.Lqsq_base:
    .set _d, -256
    .rept 256
    .half (_d * _d) >> 2
    .set _d, _d + 1
    .endr
.Lqsq_zero:
    .rept 512
    .half (_d * _d) >> 2
    .set _d, _d + 1
    .endr
