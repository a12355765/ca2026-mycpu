// SPDX-License-Identifier: MIT
#include <mmio.h>
#include <stdint.h>
#include <stdio.h>

#define ZICSR_ON ".option push\n.option arch, +zicsr\n"
#define ZICSR_OFF "\n.option pop"
#define CSRR(csr)                                                         \
    ({                                                                    \
        uint32_t v_;                                                      \
        __asm__ volatile(ZICSR_ON "csrr %0, " #csr ZICSR_OFF : "=r"(v_)); \
        v_;                                                               \
    })
#define CSRW(csr, v) \
    __asm__ volatile(ZICSR_ON "csrw " #csr ", %0" ZICSR_OFF : : "r"(v))
#define INHIBIT_ALL 0x7fdu

static volatile uint32_t ram_slot;

__attribute__((noinline)) static void store_loop(volatile uint32_t *dst,
                                                 uint32_t n)
{
    __asm__ volatile(
        "mv   t0, %1\n"
        "li   t1, 0x123456\n"
        "1:\n"
        "sw   t1, 0(%0)\n"
        "addi t0, t0, -1\n"
        "bne  t0, zero, 1b\n"
        :
        : "r"(dst), "r"(n)
        : "t0", "t1", "memory");
}

static void measure(const char *tag, volatile uint32_t *dst, uint32_t n)
{
    CSRW(mcountinhibit, INHIBIT_ALL);
    CSRW(mhpmevent3, HPM_EVENT_DIVIDER_BUSY);
    CSRW(mhpmevent4, HPM_EVENT_TAKEN_BRANCH);
    CSRW(mhpmevent5, HPM_EVENT_TRAP_TAKEN);
    CSRW(mhpmevent6, HPM_EVENT_LOAD_USE_STALL);
    CSRW(mhpmevent7, HPM_EVENT_FLUSH_BUBBLE);
    CSRW(mhpmevent8, HPM_EVENT_INSTRUCTION_WAIT);
    CSRW(mhpmevent9, HPM_EVENT_DATA_WAIT);
    CSRW(mhpmevent10, HPM_EVENT_OTHER);
    CSRW(mcycle, 0);
    CSRW(minstret, 0);
    CSRW(mhpmcounter4, 0);
    CSRW(mhpmcounter7, 0);
    CSRW(mhpmcounter8, 0);
    CSRW(mhpmcounter9, 0);
    CSRW(mhpmcounter10, 0);
    CSRW(mcountinhibit, 0);

    store_loop(dst, n);

    CSRW(mcountinhibit, INHIBIT_ALL);
    uint32_t cyc = CSRR(mcycle), ir = CSRR(minstret);
    uint32_t h2 = CSRR(mhpmcounter4), h5 = CSRR(mhpmcounter7);
    uint32_t h6 = CSRR(mhpmcounter8), h7 = CSRR(mhpmcounter9);
    uint32_t h8 = CSRR(mhpmcounter10);
    CSRW(mcountinhibit, 0);
    printf(
        "perf: %s n=%u mcycle=%u minstret=%u hpm2=%u hpm5=%u hpm6=%u hpm7=%u "
        "hpm8=%u\n",
        tag, (unsigned) n, (unsigned) cyc, (unsigned) ir, (unsigned) h2,
        (unsigned) h5, (unsigned) h6, (unsigned) h7, (unsigned) h8);
}

int main(void)
{
    volatile uint32_t *vga_pal0 =
        (volatile uint32_t *) (uintptr_t) (VGA_BASE + VGA_PALETTE);
    measure("ram", &ram_slot, 64);
    measure("vga_pal0", vga_pal0, 64);
    printf("devstore: ok\n");
    return 0;
}
