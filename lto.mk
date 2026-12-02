# Part of gmake-toolchain-helper (see README.md). Included by check.mk once for
# each driver whose flags enable LTO, which _TCH_D names, to check that the
# linker reads its LTO objects, as it may otherwise link none of their code
# without failing, and to have LTO keep to the code model that the flags give.

# Clang 7 and older leave the code model out of LTO objects, which LTO then
# compiles with its default, so give it to LTO, by LLVM's name for it, where
# the IR does not hold it, if LLD runs LTO or Clang hands the linker its
# plugin.
ifeq ($(TCH_$(_TCH_D)_IS_CLANG),1)
    override _TCH_D_CODE_MODEL := $(patsubst -mcmodel=%,%,$(lastword $(filter -mcmodel=%,$($(_TCH_D)) $(call _TCH_FLAGS,$(_TCH_D)))))
    ifneq ($(_TCH_D_CODE_MODEL),)
        ifeq ($(shell $(_TCH_SH) $(call TCH_COMPILE,$(_TCH_D),-S -emit-llvm -o -) | awk '/^; ModuleID/{m=1} /"Code Model"/{c=1} END{print m && !c}'),1)
            override _TCH_D_CODE_MODEL := $(patsubst medlow,small,$(patsubst medany,medium,$(patsubst normal,small,$(patsubst extreme,large,$(_TCH_D_CODE_MODEL)))))
            ifneq ($(_TCH_LLD_VERSION),)
                override LDFLAGS += -Wl,-mllvm,-code-model=$(_TCH_D_CODE_MODEL)
            else ifeq ($(TCH_$(_TCH_LINK)_IS_CLANG)$(_TCH_LINK_LTO),11)
                override LDFLAGS += -Wl,-plugin-opt=-code-model=$(_TCH_D_CODE_MODEL)
            endif
        endif
    endif
endif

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
