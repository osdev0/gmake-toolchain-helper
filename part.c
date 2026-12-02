/* Part of gmake-toolchain-helper (see README.md). The part of the test program
   in link.c that each driver compiles, as TCH_PART_CC or TCH_PART_CXX says,
   with LTO where the build uses it, and which the rest calls, and is called
   by. */
#ifdef __cplusplus
extern "C" {
#endif

#ifdef TCH_PART_CC
#   define TCH_PART tch_part_c
#   define TCH_OFFSET 1
#else
#   define TCH_PART tch_part_cxx
#   define TCH_OFFSET 2
#endif

int tch_pad_1(int value);
int TCH_PART(int value);

/* LLD 9 and newer do not take the debug information that Clang 8 and older
   give a loop once it is inlined. */
static int tch_loop(int value) {
    int result = 0;

    while (value > 0) {
        result = tch_pad_1(result);
        value--;
    }

    return result;
}

/* These share a section, within which compilers that relax code leave it to
   the linker to align the second, as link.c says. */
__attribute__((__noinline__, __aligned__(64), __section__(".text.tch_pair")))
static int tch_pair_1(int value) {
    return value + 1;
}

__attribute__((__noinline__, __aligned__(64), __section__(".text.tch_pair")))
static int tch_pair_2(int value) {
    return value + 2;
}

int TCH_PART(int value) {
    return tch_loop(value) + tch_pair_1(value) + tch_pair_2(value)
         + TCH_OFFSET;
}

#ifdef __cplusplus
}
#endif
