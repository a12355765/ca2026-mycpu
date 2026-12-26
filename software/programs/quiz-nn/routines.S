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

    .globl quiz_rank
    .type quiz_rank, @function
quiz_rank:                      # a0 = p * 1197 + o (1197 = 19 * 63)
    slli    t0, a0, 1
    slli    t1, a0, 4
    add     t0, t0, a0          # 3 * p
    add     t0, t0, t1          # 19 * p
    slli    t1, t0, 6           # 19 * 64 * p = 1216 * p
    sub     t0, t1, t0          # 1197 * p
    add     a0, t0, a1
    ret
    .size quiz_rank, .-quiz_rank

    .globl quiz_slot
    .type quiz_slot, @function
quiz_slot:                      # a0 = quiz_states + 130 * i
    lui     t0, %hi(quiz_states)
    slli    t1, a0, 7           # 128 * i
    slli    a0, a0, 1           # 2 * i
    addi    t0, t0, %lo(quiz_states)
    add     a0, a0, t1          # 130 * i
    add     a0, a0, t0
    ret
    .size quiz_slot, .-quiz_slot

    .globl quiz_state_copy
    .type quiz_state_copy, @function
quiz_state_copy:                # copy 130 bytes: quiz_states[dst] = quiz_states[src] (even)
    beq     a0, a1, .Lcopy_done
    lui     t4, %hi(quiz_states)
    slli    t0, a0, 7
    slli    a0, a0, 1
    slli    t1, a1, 7
    slli    a1, a1, 1
    addi    t4, t4, %lo(quiz_states)
    add     a0, a0, t0
    add     a1, a1, t1
    add     a0, a0, t4          # dst ptr
    add     a1, a1, t4          # src ptr

    .irp off, 0, 16, 32, 48, 64, 80, 96, 112
    lw      t0, (\off + 0)(a1)
    lw      t1, (\off + 4)(a1)
    lw      t2, (\off + 8)(a1)
    lw      t3, (\off + 12)(a1)
    sw      t0, (\off + 0)(a0)
    sw      t1, (\off + 4)(a0)
    sw      t2, (\off + 8)(a0)
    sw      t3, (\off + 12)(a0)
    .endr

    lhu     t0, 128(a1)
    sh      t0, 128(a0)
.Lcopy_done:
    ret
    .size quiz_state_copy, .-quiz_state_copy

    .globl quiz_mul16
    .type quiz_mul16, @function
quiz_mul16:                     # a0 = a * b mod 2^32 (a: any 32-bit, b: -4096..4096)
    srai    t0, a1, 31
    lui     t6, %hi(.Lqsq_zero)
    xor     a0, a0, t0
    xor     a1, a1, t0
    sub     a0, a0, t0
    sub     a1, a1, t0          # ub in 0..4096 (max 2 bytes)
    beqz    a1, .Lm16_zero
    addi    t6, t6, %lo(.Lqsq_zero)
    andi    a2, a0, 0xFF        # a0_b
    srli    a3, a0, 8
    srli    a4, a0, 16
    srli    a5, a0, 24          # a3_b
    andi    a3, a3, 0xFF        # a1_b
    andi    a4, a4, 0xFF        # a2_b
    andi    a6, a1, 0xFF        # b0
    srli    a7, a1, 8           # b1 (0..16)

    MUL8X8_PAIR a0, t2, a2, a3, a6, t6, t0, t1, t2, t3
    slli    t2, t2, 8
    add     a0, a0, t2
    MUL8X8_PAIR t0, t2, a4, a5, a6, t6, t0, t1, t2, t3
    slli    t0, t0, 16
    slli    t2, t2, 24
    add     a0, a0, t0
    add     a0, a0, t2
    beqz    a7, .Lm16_done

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
    sub     t0, t0, t1
    slli    t0, t0, 24
    add     a0, a0, t0
.Lm16_done:
    ret
.Lm16_zero:
    li      a0, 0
    ret
    .size quiz_mul16, .-quiz_mul16

# Internal signed 16x13 multiply for quiz_net: |a0| <= 32768, |a1| <= 4096, s2 = .Lqsq_zero.
# Returns in a0 via jr t6. Preserves a3..a7, s0..s2, ra, sp.
.Lnet_mul:
    srai    t0, a0, 31
    srai    t1, a1, 31
    xor     t5, t0, t1          # sign mask
    xor     a0, a0, t0
    xor     a1, a1, t1
    sub     a0, a0, t0          # |a0| (0..32768)
    sub     a1, a1, t1          # |a1| (0..4096)
    andi    t4, a0, 0xFF        # ua0
    srli    a2, a0, 8           # ua1
    andi    a0, a1, 0xFF        # ub0 (temp in a0 -> moved before overwrite)
    srli    a1, a1, 8           # ub1 (0..16)
    MUL8X8_PAIR t0, t2, t4, a2, a0, s2, t0, t1, t2, t3
    slli    t2, t2, 8
    add     a0, t0, t2
    beqz    a1, 1f
    MUL8X8_PAIR t0, t2, t4, a2, a1, s2, t0, t1, t2, t3
    slli    t0, t0, 8
    slli    t2, t2, 16
    add     a0, a0, t0
    add     a0, a0, t2
1:
    xor     a0, a0, t5
    sub     a0, a0, t5
    jr      t6

    .globl quiz_net
    .type quiz_net, @function
quiz_net:                       # a0 = net(u = a0, p = a1)
    addi    sp, sp, -16
    sw      s0, 0(sp)
    sw      s1, 4(sp)
    sw      s2, 8(sp)

    lh      t0, 48(a1)          # B2
    lui     s2, %hi(.Lqsq_zero)
    mv      a3, a0              # u (0..4096)
    mv      a4, a1              # p_cur (&W[0])
    addi    a5, a1, 16          # p_end (&W[8])
    addi    a6, a1, 50          # &TAB[0]
    addi    s2, s2, %lo(.Lqsq_zero)
    slli    a7, t0, 12          # acc = B2 * 4096
    lui     s0, 8
    addi    s0, s0, -1          # s0 = 32767

.Lnet_loop:
    lh      a0, 0(a4)           # W[j]
    mv      a1, a3              # u
    jal     t6, .Lnet_mul       # W[j] * u
    lh      t0, 16(a4)          # B[j]
    srai    a0, a0, 12
    lui     t1, 4               # 16384
    add     a0, a0, t0          # z = ((W[j] * u) >> 12) + B[j]
    add     t0, a0, t1          # t = z + 16384

    # branchless clamp t to [0, 32767]
    srai    t1, t0, 31
    not     t1, t1
    and     t0, t0, t1          # max(t, 0)
    sub     t1, t0, s0          # t - 32767
    srai    t2, t1, 31
    and     t1, t1, t2
    add     t0, s0, t1          # min(t, 32767)

    srli    t1, t0, 10          # i = t >> 10
    andi    a1, t0, 1023        # f = t & 1023
    slli    t1, t1, 1
    add     t1, a6, t1          # &TAB[i]
    lh      s1, 0(t1)           # TAB[i]
    lh      t2, 2(t1)           # TAB[i + 1]
    sub     a0, t2, s1          # TAB[i + 1] - TAB[i]
    jal     t6, .Lnet_mul       # (TAB[i + 1] - TAB[i]) * f
    srai    a0, a0, 10
    lh      t0, 32(a4)          # V[j]
    add     a1, s1, a0          # act = TAB[i] + (...)
    mv      a0, t0              # V[j]
    jal     t6, .Lnet_mul       # V[j] * act
    addi    a4, a4, 2
    add     a7, a7, a0          # acc += V[j] * act
    bne     a4, a5, .Lnet_loop

    srai    a0, a7, 12
    lw      s0, 0(sp)
    lw      s1, 4(sp)
    lw      s2, 8(sp)
    addi    sp, sp, 16
    ret
    .size quiz_net, .-quiz_net

    .globl quiz_dfs
    .type quiz_dfs, @function
quiz_dfs:                       # a0 = sum_{m=0..n} (x ^ m), n = a0, x = a1
    beqz    a0, .Ldfs_base
    addi    sp, sp, -16
    sw      ra, 4(sp)
    xor     t0, a1, a0          # x ^ n
    addi    a0, a0, -1          # n - 1
    sw      t0, 0(sp)
    jal     ra, quiz_dfs
    lw      t0, 0(sp)
    lw      ra, 4(sp)
    addi    sp, sp, 16
    add     a0, a0, t0
    ret
.Ldfs_base:
    mv      a0, a1
    ret
    .size quiz_dfs, .-quiz_dfs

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
