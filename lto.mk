# Part of gmake-toolchain-helper (see README.md). Included by check.mk once
# for each driver whose flags enable LTO, which _TCH_D names, to check that
# the linker can take its LTO objects, as it finds out only at the final
# link, if at all.

override _TCH_D_MAJOR := $(call _TCH_MAJOR,$(_TCH_D))

ifeq ($(TCH_$(_TCH_D)_IS_CLANG),1)
    ifneq ($(_TCH_LLD_MAJOR),)
        # LLVM reads the bitcode of its own and older versions only.
        ifeq ($(shell test '$(_TCH_LLD_MAJOR)' -lt '$(_TCH_D_MAJOR)' 2>/dev/null && echo 1),1)
            $(error LLD $(_TCH_LLD_MAJOR) cannot read the LTO objects of the newer Clang $(_TCH_D_MAJOR): use LLD $(_TCH_D_MAJOR) or newer)
        endif
    else
        # Other linkers read them through the plugin of the Clang that
        # links, which it hands them only when linking with LTO, and which
        # is as old as that Clang.
        ifneq ($(TCH_$(_TCH_LINK)_IS_CLANG)$(TCH_$(_TCH_LINK)_LTO),11)
            $(error The LTO objects of $(_TCH_COMMAND_$(_TCH_D)), which is Clang, need LLD, or Clang linking with LTO, to link them, which $(_TCH_COMMAND_$(_TCH_LINK)) does not)
        endif
        ifeq ($(shell test '$(_TCH_LINK_MAJOR)' -lt '$(_TCH_D_MAJOR)' 2>/dev/null && echo 1),1)
            $(error Clang $(_TCH_LINK_MAJOR) cannot link the LTO objects of the newer Clang $(_TCH_D_MAJOR))
        endif
    endif
else
    # Only GCC hands the linker the plugin that reads GCC's LTO objects,
    # and only GCC of the same version reads them.
    ifeq ($(TCH_$(_TCH_LINK)_IS_CLANG),1)
        $(error The LTO objects of $(_TCH_COMMAND_$(_TCH_D)), which is GCC, need GCC to link them, not $(_TCH_COMMAND_$(_TCH_LINK)), which is Clang)
    endif
    ifneq ($(_TCH_D_MAJOR),$(_TCH_LINK_MAJOR))
        $(error GCC $(_TCH_LINK_MAJOR) cannot read the LTO objects of GCC $(_TCH_D_MAJOR))
    endif
    # LLD ignores the plugin, linking none of the code in LTO objects.
    ifneq ($(_TCH_LLD_MAJOR),)
        ifeq ($(_TCH_LD_PLUGIN),1)
            $(error GCC does LTO through a linker plugin that LLD ignores: use another linker or add -fno-use-linker-plugin to $(_TCH_FLAGS_VAR_$(_TCH_LINK)))
        endif
    endif
endif
