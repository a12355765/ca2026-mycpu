// SPDX-License-Identifier: MIT
    .text

    .globl quiz_mk_i
    .type quiz_mk_i, @function
quiz_mk_i:                      # a0=opcode, a1=funct3, a2=rd, a3=rs1, a4=imm
    slli    a4, a4, 20
    slli    a3, a3, 15
    slli    a1, a1, 12
    slli    a2, a2, 7
    or      a0, a0, a2
    or      a1, a1, a3
    or      a0, a0, a4
    or      a0, a0, a1
    ret
    .size quiz_mk_i, .-quiz_mk_i

    .globl quiz_mk_s
    .type quiz_mk_s, @function
quiz_mk_s:                      # a0=funct3, a1=rs1, a2=rs2, a3=imm
    srli    t0, a3, 5
    andi    t1, a3, 0x1F
    slli    a0, a0, 12
    slli    a1, a1, 15
    slli    a2, a2, 20
    slli    t0, t0, 25
    slli    t1, t1, 7
    or      a0, a0, a1
    or      a2, a2, t0
    ori     t1, t1, 0x23
    or      a0, a0, a2
    or      a0, a0, t1
    ret
    .size quiz_mk_s, .-quiz_mk_s

    .globl quiz_mk_b
    .type quiz_mk_b, @function
quiz_mk_b:                      # a0=funct3, a1=rs1, a2=rs2, a3=off
    srli    t0, a3, 12          # off[12] at bit 0
    andi    t1, a3, 0x7E0       # off[10:5]
    andi    t2, a3, 0x1E        # off[4:1]
    srli    t3, a3, 4           # off[11] at bit 7
    slli    a0, a0, 12
    slli    a1, a1, 15
    slli    a2, a2, 20
    slli    t0, t0, 31          # off[12] -> bit 31
    slli    t1, t1, 20          # off[10:5] -> bits 30:25
    slli    t2, t2, 7           # off[4:1] -> bits 11:8
    andi    t3, t3, 0x80        # off[11] -> bit 7
    or      a0, a0, a1
    or      t0, t0, t1
    or      t2, t2, t3
    ori     a2, a2, 0x63
    or      a0, a0, a2
    or      t0, t0, t2
    or      a0, a0, t0
    ret
    .size quiz_mk_b, .-quiz_mk_b

    .globl quiz_mk_j
    .type quiz_mk_j, @function
quiz_mk_j:                      # a0=rd, a1=off (signed 21-bit even, sign-extended)
    lui     t0, 0x800FF         # mask for off[31]==off[20] and off[19:12]
    andi    t1, a1, 0x7FE       # off[10:1]
    srli    t2, a1, 11          # off[11] at bit 0
    slli    a0, a0, 7           # rd -> bits 11:7
    and     t0, a1, t0          # w[31] | w[19:12]
    slli    t1, t1, 20          # w[30:21]
    andi    t2, t2, 1
    ori     a0, a0, 0x6F
    slli    t2, t2, 20          # w[20]
    or      t0, t0, t1
    or      a0, a0, t2
    or      a0, a0, t0
    ret
    .size quiz_mk_j, .-quiz_mk_j

    .globl quiz_mk_u
    .type quiz_mk_u, @function
quiz_mk_u:                      # a0=opcode, a1=rd, a2=imm20
    slli    a2, a2, 12
    slli    a1, a1, 7
    or      a0, a0, a1
    or      a0, a0, a2
    ret
    .size quiz_mk_u, .-quiz_mk_u
