// SPDX-License-Identifier: MIT
#include <stdint.h>
#include <stdio.h>

static volatile uint32_t buf[4];

__attribute__((noinline)) static uint32_t run_loop(uint32_t n,
                                                   volatile uint32_t *p)
{
    uint32_t sum = 0;

#ifdef __riscv_mul
    __asm__ volatile(
        "mv t0, %1\n"
        "mv t1, %1\n"
        "mv t2, %2\n"
        "1:\n"
        "mul a1, t1, t1\n"
        "sw  a1, 4(t2)\n"
        "addi t1, t1, 1\n"
        "addi t0, t0, -1\n"
        "bne t0, zero, 1b\n"
        "lw  %0, 4(t2)\n"
        : "=r"(sum)
        : "r"(n), "r"(p)
        : "t0", "t1", "t2", "a1", "memory");
#else
    for (uint32_t i = 0; i < n; i++)
        p[1] = (n + i) * (n + i);
    sum = p[1];
#endif
    return sum;
}

int main(void)
{
    uint32_t r = run_loop(20, buf);
    printf("mulstore: %u\n", (unsigned) r);
    return 0;
}
