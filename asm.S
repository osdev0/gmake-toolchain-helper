/* Part of gmake-toolchain-helper (see README.md). The part of the test program
   in link.c that each driver assembles, as TCH_PART_CC or TCH_PART_CXX says,
   as some compilers leave alignment to linker relaxation where they assemble
   but not where they compile. Under LLD, which may assert before it has
   relaxed, what link.lds asks about is data, and where the code ends up is
   read from the map of the link. */
#ifdef TCH_PART_CC
#   define TCH_ASM tch_asm_c
#   define TCH_ALIGNED tch_aligned_c
#else
#   define TCH_ASM tch_asm_cxx
#   define TCH_ALIGNED tch_aligned_cxx
#endif

    .section .text.tch_asm, "ax"
    .globl TCH_ASM
TCH_ASM:
    nop
    .p2align 6
#ifndef TCH_LLD
    .globl TCH_ALIGNED
TCH_ALIGNED:
#else
tch_asm_aligned:
#endif
    nop

#ifdef TCH_LLD
    .section .data.tch_asm, "aw"
    .byte 1
    .p2align 6
    .globl TCH_ALIGNED
TCH_ALIGNED:
    .byte 2
#endif

    .section .note.GNU-stack, "", %progbits
