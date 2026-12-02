/* Part of gmake-toolchain-helper (see README.md). The test program that the
   linker is checked with, which link.lds links. */
#ifdef __cplusplus
extern "C" {
#endif

int tch_entry(void);
int tch_pad_1(int value);
int tch_pad_2(int value);
int tch_pad_3(int value);

/* The linker script asks where tch_aligned_1 and the others end up: they are
   functions, but data for LLD, which may assert before it has relaxed, which
   moves functions. */
#ifdef TCH_LLD
int tch_function_1(int value);
int tch_function_2(int value);
int tch_function_3(int value);

extern int tch_aligned_1, tch_aligned_2, tch_aligned_3;
__attribute__((__aligned__(64))) int tch_aligned_1 = 1;
__attribute__((__aligned__(64))) int tch_aligned_2 = 2;
__attribute__((__aligned__(64))) int tch_aligned_3 = 3;
#else
int tch_function_1(int value) __asm__ ("tch_aligned_1");
int tch_function_2(int value) __asm__ ("tch_aligned_2");
int tch_function_3(int value) __asm__ ("tch_aligned_3");
#endif

int tch_lto_c(int value);
int tch_lto_cxx(int value);

/* Nothing refers to this, so only KEEP keeps it. */
extern const int tch_kept;
__attribute__((__used__, __section__(".tch_keep"))) const int tch_kept = 1;

extern int tch_data;
int tch_data = 5;

/* A PIE has a relative relocation for this, in the form that the flags ask
   for. */
extern int *tch_pointer;
int *tch_pointer = &tch_data;

/* Each pad, of a size of its own, leaves what follows out of place unless it
   is aligned. */
__attribute__((__noinline__)) int tch_pad_1(int value) {
    return (value << 1) + value + 1;
}

__attribute__((__noinline__, __aligned__(64))) int tch_function_1(int value) {
    return value + 1;
}

__attribute__((__noinline__)) int tch_pad_2(int value) {
    return (value ^ tch_data) + (value & 5);
}

__attribute__((__noinline__, __aligned__(64))) int tch_function_2(int value) {
    return value + 2;
}

__attribute__((__noinline__)) int tch_pad_3(int value) {
    return (value << 2) + (value ^ 9) + (value | 3) + tch_data;
}

__attribute__((__noinline__, __aligned__(64))) int tch_function_3(int value) {
    return value + 3;
}

int tch_entry(void) {
#ifdef TCH_LLD
    tch_data += tch_aligned_1 + tch_aligned_2 + tch_aligned_3;
#endif
#ifdef TCH_LTO_CC
    tch_data += tch_lto_c(1);
#endif
#ifdef TCH_LTO_CXX
    tch_data += tch_lto_cxx(2);
#endif
    return tch_function_1(tch_data) + tch_pad_1(2) + tch_function_2(3) + tch_pad_2(4)
         + tch_function_3(5) + tch_pad_3(*tch_pointer);
}

#ifdef __cplusplus
}
#endif
