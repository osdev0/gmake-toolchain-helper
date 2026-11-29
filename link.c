/* Part of gmake-toolchain-helper (see README.md). The test program that the
   linker is checked with, which link.lds links. */
#ifdef __cplusplus
extern "C" {
#endif

/* LLD may assert before it has relaxed, which moves functions, so it is asked
   about data instead. */
#ifdef TCH_LLD
#define TCH_FUNCTION(n) tch_function_##n
extern int tch_aligned_1, tch_aligned_2, tch_aligned_3;
__attribute__((__aligned__(64))) int tch_aligned_1 = 1;
__attribute__((__aligned__(64))) int tch_aligned_2 = 2;
__attribute__((__aligned__(64))) int tch_aligned_3 = 3;
#else
#define TCH_FUNCTION(n) tch_aligned_##n
#endif

int tch_entry(void);
int tch_pad_1(int);
int TCH_FUNCTION(1)(int);
int tch_pad_2(int);
int TCH_FUNCTION(2)(int);
int tch_pad_3(int);
int TCH_FUNCTION(3)(int);

/* Nothing refers to this, so only KEEP keeps it. */
extern const int tch_kept;
__attribute__((__used__, __section__(".tch_keep"))) const int tch_kept = 1;

extern int tch_data;
int tch_data = 5;

/* Each pad, of a size of its own, leaves what follows out of place unless it
   is aligned. */
__attribute__((__noinline__)) int tch_pad_1(int x) {
    return (x << 1) + x + 1;
}
__attribute__((__noinline__, __aligned__(64))) int TCH_FUNCTION(1)(int x) {
    return x + 1;
}
__attribute__((__noinline__)) int tch_pad_2(int x) {
    return (x ^ tch_data) + (x & 5);
}
__attribute__((__noinline__, __aligned__(64))) int TCH_FUNCTION(2)(int x) {
    return x + 2;
}
__attribute__((__noinline__)) int tch_pad_3(int x) {
    return (x << 2) + (x ^ 9) + (x | 3) + tch_data;
}
__attribute__((__noinline__, __aligned__(64))) int TCH_FUNCTION(3)(int x) {
    return x + 3;
}

int tch_entry(void) {
#ifdef TCH_LLD
    tch_data += tch_aligned_1 + tch_aligned_2 + tch_aligned_3;
#endif
    return TCH_FUNCTION(1)(tch_data) + tch_pad_1(2) + TCH_FUNCTION(2)(3) + tch_pad_2(4)
         + TCH_FUNCTION(3)(5) + tch_pad_3(6);
}

#ifdef __cplusplus
}
#endif
