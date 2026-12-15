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
.type TCH_ASM, %function
TCH_ASM:
    nop
.size TCH_ASM, . - TCH_ASM
.balign 64
#ifndef TCH_LLD
.globl TCH_ALIGNED
.type TCH_ALIGNED, %function
TCH_ALIGNED:
    nop
.size TCH_ALIGNED, . - TCH_ALIGNED
#else
.type tch_asm_aligned, %function
tch_asm_aligned:
    nop
.size tch_asm_aligned, . - tch_asm_aligned
#endif

#ifdef TCH_LLD
.section .data.tch_asm, "aw"
.byte 1
.balign 64
.globl TCH_ALIGNED
.type TCH_ALIGNED, %object
TCH_ALIGNED:
.byte 2
.size TCH_ALIGNED, . - TCH_ALIGNED
#endif

.section .note.GNU-stack, "", %progbits
