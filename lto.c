/* Part of gmake-toolchain-helper (see README.md). The part of the test program
   in link.c that is compiled with LTO, where the build uses it, and which the
   rest calls, and is called by. */
#ifdef __cplusplus
extern "C" {
#endif

int tch_pad_1(int value);
int tch_lto_c(int value);
int tch_lto_cxx(int value);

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

#ifdef TCH_LTO_CC
int tch_lto_c(int value) {
    return tch_loop(value) + 1;
}
#endif

#ifdef TCH_LTO_CXX
int tch_lto_cxx(int value) {
    return tch_loop(value) + 2;
}
#endif

#ifdef __cplusplus
}
#endif
