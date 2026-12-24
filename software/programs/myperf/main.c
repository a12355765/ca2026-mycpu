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

static volatile uint32_t n_iters = 16;

__attribute__((noinline)) static uint32_t my_work(uint32_t n)
{
    uint32_t acc = 0;

    for (uint32_t i = 1; i <= n; i++) {
        uint32_t q = (i * 1000u + 7u) / (i + 2u);
        __asm__ volatile("" : "+r"(q));
        acc += q;
    }
    return acc;
}

int main(void)
{
    uint32_t c[10];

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
    uint32_t n = n_iters;
    CSRW(mcountinhibit, 0);

    uint32_t result = my_work(n);

#ifndef SHIFT_STOP
    CSRW(mcountinhibit, INHIBIT_ALL);
    __asm__ volatile("addi x0, x0, 0");
#else
    __asm__ volatile("addi x0, x0, 0");
    CSRW(mcountinhibit, INHIBIT_ALL);
#endif
    c[0] = CSRR(mcycle);
    c[1] = CSRR(minstret);
    c[2] = CSRR(mhpmcounter3);
    c[3] = CSRR(mhpmcounter4);
    c[4] = CSRR(mhpmcounter5);
    c[5] = CSRR(mhpmcounter6);
    c[6] = CSRR(mhpmcounter7);
    c[7] = CSRR(mhpmcounter8);
    c[8] = CSRR(mhpmcounter9);
    c[9] = CSRR(mhpmcounter10);

    printf("work: %08x\n", (unsigned) result);
    printf("perf: mcycle %u\n", (unsigned) c[0]);
    printf("perf: minstret %u\n", (unsigned) c[1]);
    for (int e = 1; e <= 8; e++)
        printf("perf: event %d %u\n", e, (unsigned) c[e + 1]);
    uint32_t part = c[2] + c[5] + c[6] + c[7] + c[8] + c[9];
    printf("partition: %s\n", (c[0] - c[1] == part) ? "exact" : "mismatch");
    CSRW(mcountinhibit, 0);
    return (c[0] - c[1] == part) ? 0 : 1;
}
