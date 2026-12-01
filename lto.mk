# Part of gmake-toolchain-helper (see README.md). Included by check.mk once for
# each driver whose flags enable LTO, which _TCH_D names, to check that the
# linker can take its LTO objects, as it finds out only at the final link, if
# at all.

override _TCH_D_MAJOR := $(call _TCH_MAJOR,$(_TCH_D))

# Check if its objects hold only what LTO reads, rather than regular code as
# well, as with -ffat-lto-objects, which any linker can link.
override _TCH_D_LTO_ONLY := $(shell $(_TCH_SH) ! $(call TCH_COMPILE,$(_TCH_D),-S -o -) | grep -qE '__gnu_lto_slim|^; ModuleID'; echo $$?)

ifeq ($(TCH_$(_TCH_D)_IS_CLANG),1)
    ifneq ($(_TCH_LLD_MAJOR),)
        # LLVM reads the bitcode of its own and older versions only.
        ifeq ($(shell test '$(_TCH_LLD_MAJOR)' -lt '$(_TCH_D_MAJOR)' 2>/dev/null && echo 1),1)
            $(error LLD $(_TCH_LLD_MAJOR) cannot read the LTO objects of the newer Clang $(_TCH_D_MAJOR): use LLD $(_TCH_D_MAJOR) or newer)
        endif
    else
        # Other linkers read them through the plugin of the Clang that links,
        # which it hands them only when linking with LTO, and which is as old
        # as that Clang.
        ifeq ($(_TCH_D_LTO_ONLY),1)
            ifneq ($(TCH_$(_TCH_LINK)_IS_CLANG)$(_TCH_LINK_LTO),11)
                $(error The LTO objects of $(_TCH_COMMAND_$(_TCH_D)), which is Clang, need LLD, or Clang linking with LTO, to link them, which $(_TCH_COMMAND_$(_TCH_LINK)) does not)
            endif
            ifeq ($(shell test '$(_TCH_LINK_MAJOR)' -lt '$(_TCH_D_MAJOR)' 2>/dev/null && echo 1),1)
                $(error Clang $(_TCH_LINK_MAJOR) cannot link the LTO objects of the newer Clang $(_TCH_D_MAJOR))
            endif
            ifneq ($(_TCH_LD_PLUGIN),1)
                $(error The LTO objects of $(_TCH_COMMAND_$(_TCH_D)) need the linker plugin of Clang, which it does not hand this linker: use LLD or disable LTO)
            endif
        endif
    endif
else
    # Only GCC hands the linker the plugin that reads GCC's LTO objects, and
    # only GCC of the same version reads them.
    ifeq ($(TCH_$(_TCH_LINK)_IS_CLANG),1)
        ifeq ($(_TCH_D_LTO_ONLY),1)
            $(error The LTO objects of $(_TCH_COMMAND_$(_TCH_D)), which is GCC, need GCC to link them, not $(_TCH_COMMAND_$(_TCH_LINK)), which is Clang)
        endif
    else
        ifneq ($(_TCH_D_MAJOR),$(_TCH_LINK_MAJOR))
            $(error GCC $(_TCH_LINK_MAJOR) cannot read the LTO objects of GCC $(_TCH_D_MAJOR))
        endif
        # Without the plugin, which LLD ignores, the linker links none of the
        # code in LTO objects that hold nothing else, often without failing.
        ifeq ($(_TCH_D_LTO_ONLY),1)
            ifneq ($(_TCH_LD_PLUGIN),1)
                $(error The LTO objects of $(_TCH_COMMAND_$(_TCH_D)) need the linker plugin of GCC, which the link is told not to use: have it use the plugin or disable LTO)
            endif
            ifneq ($(_TCH_LLD_MAJOR),)
                $(error GCC does LTO through a linker plugin that LLD ignores: use GNU ld or gold$(_TCH_COMMA) or Clang$(_TCH_COMMA) or disable LTO)
            endif
        endif
    endif
endif
