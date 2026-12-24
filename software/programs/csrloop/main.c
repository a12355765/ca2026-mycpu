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

__attribute__((noinline)) static uint32_t read_loop(uint32_t n)
{
    uint32_t acc = 0;

    __asm__ volatile(ZICSR_ON
                     "mv t0, %1\n"
                     "li %0, 0\n"
                     "1:\n"
                     "csrr t1, minstret\n"
                     "add  %0, %0, t1\n"
                     "addi t0, t0, -1\n"
                     "bne  t0, zero, 1b\n" ZICSR_OFF
                     : "=&r"(acc)
                     : "r"(n)
                     : "t0", "t1");
    return acc;
}

int main(void)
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
    CSRW(mhpmcounter3, 0);
    CSRW(mhpmcounter4, 0);
    CSRW(mhpmcounter5, 0);
    CSRW(mhpmcounter6, 0);
    CSRW(mhpmcounter7, 0);
    CSRW(mhpmcounter8, 0);
    CSRW(mhpmcounter9, 0);
    CSRW(mhpmcounter10, 0);
    CSRW(mcountinhibit, 0);

    uint32_t acc = read_loop(50);

    CSRW(mcountinhibit, INHIBIT_ALL);
    uint32_t cyc = CSRR(mcycle), ir = CSRR(minstret);
    uint32_t h1 = CSRR(mhpmcounter3), h2 = CSRR(mhpmcounter4);
    uint32_t h4 = CSRR(mhpmcounter6), h5 = CSRR(mhpmcounter7);
    uint32_t h8 = CSRR(mhpmcounter10);
    CSRW(mcountinhibit, 0);

    printf("csrloop: ok\n");
    printf(
        "perf: acc=%u mcycle=%u minstret=%u hpm1=%u hpm2=%u hpm4=%u hpm5=%u "
        "hpm8=%u\n",
        (unsigned) acc, (unsigned) cyc, (unsigned) ir, (unsigned) h1,
        (unsigned) h2, (unsigned) h4, (unsigned) h5, (unsigned) h8);
    return 0;
}
