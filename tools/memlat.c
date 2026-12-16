/* Pointer-chasing load latency by working-set size: a quick check that the L2 cache is on.
 * Build: arm-linux-gnueabihf-gcc -O2 -static -o memlat memlat.c */
#include <stdio.h>
#include <stdlib.h>
#include <time.h>

static double now(void) { struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return t.tv_sec + t.tv_nsec * 1e-9; }

int main(void) {
    static const size_t sizes_k[] = { 8, 16, 24, 64, 128, 192, 512, 2048, 8192 };
    for (unsigned s = 0; s < sizeof sizes_k / sizeof *sizes_k; s++) {
        size_t n = sizes_k[s] * 1024 / sizeof(void *), stride = 64 / sizeof(void *), lines = n / stride;
        void **a = malloc(n * sizeof(void *));
        size_t *perm = malloc(lines * sizeof(size_t));
        for (size_t i = 0; i < lines; i++) perm[i] = i;
        srand(1);
        for (size_t i = lines - 1; i > 0; i--) { size_t j = rand() % (i + 1), t = perm[i]; perm[i] = perm[j]; perm[j] = t; }
        for (size_t i = 0; i < lines; i++) a[perm[i] * stride] = &a[perm[(i + 1) % lines] * stride];
        void **p = &a[perm[0] * stride];
        long iters = 4000000;
        for (long i = 0; i < lines; i++) p = *p;          /* warm up */
        double t0 = now();
        for (long i = 0; i < iters; i++) p = *p;
        double ns = (now() - t0) * 1e9 / iters;
        printf("%6zu KiB: %6.1f ns/load%s\n", sizes_k[s], ns, p ? "" : "!");
        free(a); free(perm);
    }
    return 0;
}
