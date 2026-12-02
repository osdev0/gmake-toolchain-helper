# Part of gmake-toolchain-helper (see README.md). Included by check.mk once for
# each driver whose flags enable LTO, which _TCH_D names, to check that the
# linker reads its LTO objects, as it may otherwise link none of their code
# without failing.

# GCC's are read by a linker plugin that only GCC hands the linker, and that
# LLD ignores. Those that hold regular code as well, as with -ffat-lto-objects,
# can be linked without it.
ifneq ($(TCH_$(_TCH_D)_IS_CLANG),1)
    ifeq ($(shell $(_TCH_SH) $(call TCH_COMPILE,$(_TCH_D),-S -o -) | grep -q __gnu_lto_slim; echo $$?),0)
        ifeq ($(TCH_$(_TCH_LINK)_IS_CLANG),1)
            $(error The LTO objects of $(_TCH_COMMAND_$(_TCH_D)), which is GCC, need GCC to link them, not $(_TCH_COMMAND_$(_TCH_LINK)), which is Clang)
        endif
        ifneq ($(_TCH_LLD_VERSION),)
            $(error GCC does LTO through a linker plugin that LLD ignores: use GNU ld or gold$(_TCH_COMMA) or Clang$(_TCH_COMMA) or disable LTO)
        endif
    endif
endif
