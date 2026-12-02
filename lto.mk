# Part of gmake-toolchain-helper (see README.md). Included by check.mk once for
# each driver whose flags enable LTO, which _TCH_D names, to have LTO keep to
# the code model that its flags give.

# Clang 7 and older leave the code model out of LTO objects, which LTO then
# compiles with its default, so give it to LTO, by LLVM's name for it, where
# the IR does not hold it, if LLD runs LTO or Clang hands the linker its
# plugin. It is given once, however many drivers need it, as LLVM takes it no
# more than once.
ifeq ($(TCH_$(_TCH_D)_IS_CLANG),1)
    override _TCH_D_CODE_MODEL := $(patsubst -mcmodel=%,%,$(lastword $(filter -mcmodel=%,$($(_TCH_D)) $(call _TCH_FLAGS,$(_TCH_D)))))
    ifneq ($(_TCH_D_CODE_MODEL),)
        ifeq ($(shell $(_TCH_SH) $(call TCH_COMPILE,$(_TCH_D),-S -emit-llvm -o -) | awk '/^; ModuleID/{m=1} /"Code Model"/{c=1} END{print m && !c}'),1)
            override _TCH_D_CODE_MODEL := $(patsubst medlow,small,$(patsubst medany,medium,$(patsubst normal,small,$(patsubst extreme,large,$(_TCH_D_CODE_MODEL)))))
            ifneq ($(_TCH_LLD_VERSION),)
                override _TCH_D_CODE_MODEL := -Wl,-mllvm,-code-model=$(_TCH_D_CODE_MODEL)
            else ifeq ($(TCH_$(_TCH_LINK)_IS_CLANG)$(_TCH_LINK_LTO),11)
                # The plugin of Clang 6 leaves out a code model other than its
                # default, so that what then does not fit fails to link, but
                # for gold before 2.27, which truncates it without failing.
                ifneq ($(filter-out small,$(_TCH_D_CODE_MODEL)),)
                    ifneq ($(filter 6.%,$(call _TCH_VERSION,$(_TCH_LINK))),)
                        override _TCH_GOLD_VERSION := $(shell printf '%s\n' '$(subst ',,$(_TCH_LD_BANNER))' | sed -n 's/^GNU gold [^0-9]*\([0-9][0-9.]*\).*/\1/p')
                        ifneq ($(call _TCH_IS_OLDER,$(_TCH_GOLD_VERSION),2.27),)
                            $(error LTO with Clang 6 through gold $(_TCH_GOLD_VERSION) builds for the small code model instead, which gold before 2.27 links wrongly without failing: link with LLD, or build without LTO)
                        endif
                    endif
                endif
                override _TCH_D_CODE_MODEL := -Wl,-plugin-opt=-code-model=$(_TCH_D_CODE_MODEL)
            else
                override _TCH_D_CODE_MODEL :=
            endif
            override LDFLAGS += $(filter-out $(LDFLAGS),$(_TCH_D_CODE_MODEL))
        endif
    endif
endif
