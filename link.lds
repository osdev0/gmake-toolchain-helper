/* Part of gmake-toolchain-helper (see README.md). The linker script of the
   test program in link.c, whose assertions fail the link where it goes wrong.
   Those of how linker scripts are followed hold only where tch_check_script
   is 1, as the build links with a script of its own. It uses only what LLD 6,
   GNU ld 2.17, and gold 2.24 take, so no && or ||, which LLD 6 lacks. */
ENTRY(tch_entry)

PHDRS
{
    text PT_LOAD FLAGS(0x05); /* Read, execute */
    rodata PT_LOAD FLAGS(0x04); /* Read */
    data PT_LOAD FLAGS(0x06); /* Read, write */
}

SECTIONS
{
    . = 0x100000;

    .text : {
        *(.text .text.*)
    } :text

    . = ALIGN(0x1000);

    .rodata : {
        *(.rodata .rodata.*)
        tch_mark = .;
        KEEP(*(.tch_marked))
    } :rodata

    .tch_keep : {
        tch_keep_start = .;
        KEEP(*(.tch_keep))
        tch_keep_end = .;
    } :rodata

    .note.gnu.build-id : {
        *(.note.gnu.build-id)
    } :rodata

    /* Old LLDs leave these empty where they are placed, which old objcopies do
       not take. */
    .rela.plt : {
        *(.rela.plt)
    } :rodata

    .rela.dyn : {
        *(.rela.*)
    } :rodata

    .rel.plt : {
        *(.rel.plt)
    } :rodata

    .rel.dyn : {
        *(.rel.*)
    } :rodata

    . = ALIGN(0x1000);

    .data : {
        *(.data .data.*)
        *(.got .got.plt)
    } :data

    .bss : {
        *(.bss .bss.*)
        *(COMMON)
    } :data

    /DISCARD/ : {
        *(.eh_frame*)
        *(.note .note.*)
        *(.comment)
        *(.interp)
    }
}

ASSERT((tch_check_script == 0) + (tch_keep_end - tch_keep_start == 4), "it ignores KEEP")
ASSERT((tch_check_script == 0) +
       (tch_marked >= tch_mark) * (tch_marked - tch_mark < 4),
       "it sets symbols where the script does not")
ASSERT((tch_aligned_1 & 63) == 0, "it misaligns functions or data")
ASSERT((tch_aligned_2 & 63) == 0, "it misaligns functions or data")
ASSERT((tch_aligned_3 & 63) == 0, "it misaligns functions or data")
ASSERT((tch_aligned_c & 63) == 0, "it misaligns functions or data")
ASSERT((tch_aligned_cxx & 63) == 0, "it misaligns functions or data")
