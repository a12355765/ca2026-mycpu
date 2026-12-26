// SPDX-License-Identifier: MIT
    .text

# 2x 8x8 unsigned multiply via quarter-square table, zero load-use stalls.
# d1 = x1 * y, d2 = x2 * y (0 <= x1, x2, y <= 255). d1 may alias t1/t2; d2 may alias t3/t4.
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

.macro CLZ_INLINE dst, val, lut, t1, t2
    srli    \t1, \val, 16
    bnez    \t1, 3f
    srli    \t1, \val, 8
    bnez    \t1, 2f
    add     \t2, \lut, \val
    lbu     \dst, 0(\t2)
    addi    \dst, \dst, 24
    j       4f
2:
    add     \t2, \lut, \t1
    lbu     \dst, 0(\t2)
    addi    \dst, \dst, 16
    j       4f
3:
    srli    \t2, \t1, 8
    bnez    \t2, 1f
    add     \t2, \lut, \t1
    lbu     \dst, 0(\t2)
    addi    \dst, \dst, 8
    j       4f
1:
    add     \t2, \lut, \t2
    lbu     \dst, 0(\t2)
4:
.endm

    .globl quiz_mulu
    .type quiz_mulu, @function
quiz_mulu:                      # a0 = a * b mod 2^32 (a = a0, b = a1)
    beqz    a1, .Lmulu_zero
    beqz    a0, .Lmulu_zero
    bgeu    a0, a1, 1f          # put smaller operand in a1 for earlier byte exit
    mv      t0, a0
    mv      a0, a1
    mv      a1, t0
1:
    lui     t6, %hi(.Lqsq_zero)
    andi    a2, a0, 0xFF        # a0_b
    srli    a3, a0, 8
    srli    a4, a0, 16
    srli    a5, a0, 24          # a3_b
    addi    t6, t6, %lo(.Lqsq_zero)
    andi    a3, a3, 0xFF        # a1_b
    andi    a4, a4, 0xFF        # a2_b
    andi    a7, a1, 0xFF        # b0
    mv      a6, a1

    # byte 0 of b: (a0, a1)*b0 and (a2, a3)*b0
    MUL8X8_PAIR a0, t2, a2, a3, a7, t6, t0, t1, t2, t3
    slli    t2, t2, 8
    srli    a6, a6, 8
    add     a0, a0, t2
    MUL8X8_PAIR t0, t2, a4, a5, a7, t6, t0, t1, t2, t3
    slli    t0, t0, 16
    slli    t2, t2, 24
    add     a0, a0, t0
    add     a0, a0, t2
    beqz    a6, .Lmulu_done

    # byte 1 of b: (a0, a1)*b1 and a2*b1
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
    beqz    a6, .Lmulu_b1_end
    sub     t0, t0, t1
    slli    t0, t0, 24
    add     a0, a0, t0

    # byte 2 of b: (a0, a1)*b2
    andi    a7, a6, 0xFF
    srli    a6, a6, 8
    MUL8X8_PAIR t0, t2, a2, a3, a7, t6, t0, t1, t2, t3
    slli    t0, t0, 16
    slli    t2, t2, 24
    add     a0, a0, t0
    add     a0, a0, t2
    beqz    a6, .Lmulu_done

    # byte 3 of b: a0*b3
    add     t0, a2, a6
    sub     t1, a2, a6
    slli    t0, t0, 1
    slli    t1, t1, 1
    add     t0, t6, t0
    add     t1, t6, t1
    lhu     t0, 0(t0)
    lhu     t1, 0(t1)
.Lmulu_b1_end:
    sub     t0, t0, t1
    slli    t0, t0, 24
    add     a0, a0, t0
.Lmulu_done:
    ret
.Lmulu_zero:
    li      a0, 0
    ret
    .size quiz_mulu, .-quiz_mulu

    .globl quiz_qmul15
    .type quiz_qmul15, @function
quiz_qmul15:                    # a0 = round_ties_away((a * b) / 2^15), a,b in [-32768, 32767]
    srai    t0, a0, 31
    srai    t1, a1, 31
    lui     t6, %hi(.Lqsq_zero)
    xor     a4, t0, t1          # sign mask
    xor     a0, a0, t0
    xor     a1, a1, t1
    sub     a0, a0, t0          # |a| (0..32768)
    sub     a1, a1, t1          # |b| (0..32768)
    addi    t6, t6, %lo(.Lqsq_zero)
    andi    a2, a0, 0xFF        # ua0
    srli    a3, a0, 8           # ua1 (0..128)
    andi    a5, a1, 0xFF        # ub0
    srli    a6, a1, 8           # ub1 (0..128)

    MUL8X8_PAIR t0, t2, a2, a3, a5, t6, t0, t1, t2, t3
    lui     a0, 4               # 0x4000
    slli    t2, t2, 8
    add     a0, a0, t0
    add     a0, a0, t2
    beqz    a6, .Lqmul_done

    MUL8X8_PAIR t0, t2, a2, a3, a6, t6, t0, t1, t2, t3
    slli    t0, t0, 8
    slli    t2, t2, 16
    add     a0, a0, t0
    add     a0, a0, t2
.Lqmul_done:
    srli    a0, a0, 15
    xor     a0, a0, a4
    sub     a0, a0, a4
    ret
    .size quiz_qmul15, .-quiz_qmul15

    .globl quiz_udivmod
    .type quiz_udivmod, @function
quiz_udivmod:                   # a0 = n / d, a1 = n % d (unsigned, d != 0)
    bltu    a0, a1, .Ludiv_lt
    lui     t6, %hi(.Lclz_lut)
    addi    t6, t6, %lo(.Lclz_lut)
    CLZ_INLINE a2, a0, t6, t0, t1
    CLZ_INLINE a3, a1, t6, t0, t1
    sub     t4, a3, a2          # shift = clz(d) - clz(n) (0..31)
    li      t3, 31
    sll     t2, a1, t4          # d << shift
    sub     t3, t3, t4          # k = 31 - shift (0..31)
    mv      a1, a0              # r = n
    li      a0, 0               # q = 0
    slli    t0, t3, 4           # 16 * k
    slli    t1, t3, 2           # 4 * k
    add     t0, t0, t1          # 20 * k (5 insts per step)
    .option push
    .option norelax
    auipc   t1, 0
    add     t1, t1, t0
    jalr    zero, 12(t1)
    .rept 31
    bltu    a1, t2, 1f
    sub     a1, a1, t2
    ori     a0, a0, 1
1:
    srli    t2, t2, 1
    slli    a0, a0, 1
    .endr
    bltu    a1, t2, 1f
    sub     a1, a1, t2
    ori     a0, a0, 1
1:
    .option pop
    ret
.Ludiv_lt:
    mv      a1, a0
    li      a0, 0
    ret
    .size quiz_udivmod, .-quiz_udivmod

    .globl quiz_isqrt
    .type quiz_isqrt, @function
quiz_isqrt:                     # a0 = floor(sqrt(x)), a1 = x - a0 * a0
    beqz    a0, .Lisqrt_zero
    lui     t6, %hi(.Lclz_lut)
    addi    t6, t6, %lo(.Lclz_lut)
    CLZ_INLINE t4, a0, t6, t0, t1
    srli    t4, t4, 1           # k = clz(x) >> 1 (0..15)
    lui     t2, 0x40000         # 1 << 30
    slli    t3, t4, 1           # 2 * k
    slli    t0, t4, 4           # 16 * k
    srl     t2, t2, t3          # bit = 1 << (30 - 2*k)
    slli    t1, t4, 3           # 8 * k
    sub     a1, a0, t2          # step 0 always succeeds: rem = x - bit
    mv      a0, t2              # res = bit
    srli    t2, t2, 2           # bit >>= 2
    add     t0, t0, t1          # 24 * k (6 insts per step)
    .option push
    .option norelax
    auipc   t1, 0
    add     t1, t1, t0
    jalr    zero, 12(t1)
    .rept 15
    add     t0, a0, t2
    srli    a0, a0, 1
    bltu    a1, t0, 1f
    sub     a1, a1, t0
    add     a0, a0, t2
1:
    srli    t2, t2, 2
    .endr
    .option pop
    ret
.Lisqrt_zero:
    li      a1, 0
    ret
    .size quiz_isqrt, .-quiz_isqrt

    .globl quiz_smin
    .type quiz_smin, @function
quiz_smin:                      # a0 = min_signed(a0, a1)
    blt     a0, a1, 1f
    mv      a0, a1
1:
    ret
    .size quiz_smin, .-quiz_smin

    .globl quiz_clz5
    .type quiz_clz5, @function
quiz_clz5:                      # a0 = clz(a0), a0 != 0
    lui     t2, %hi(.Lclz_lut)
    srli    t0, a0, 16
    addi    t2, t2, %lo(.Lclz_lut)
    bnez    t0, .Lclz_hi
    srli    t0, a0, 8
    addi    t3, zero, 24
    bnez    t0, .Lclz_b1
    add     t2, t2, a0
    lbu     a0, 0(t2)
    add     a0, a0, t3
    ret
.Lclz_b1:
    add     t2, t2, t0
    lbu     a0, 0(t2)
    addi    a0, a0, 16
    ret
.Lclz_hi:
    srli    t1, t0, 8
    addi    t3, zero, 8
    bnez    t1, .Lclz_b3
    add     t2, t2, t0
    lbu     a0, 0(t2)
    add     a0, a0, t3
    ret
.Lclz_b3:
    add     t2, t2, t1
    lbu     a0, 0(t2)
    ret
    .size quiz_clz5, .-quiz_clz5

    .section .rodata
.Lclz_lut:
    .byte   8, 7
    .fill   2, 1, 6
    .fill   4, 1, 5
    .fill   8, 1, 4
    .fill   16, 1, 3
    .fill   32, 1, 2
    .fill   64, 1, 1
    .fill   128, 1, 0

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
