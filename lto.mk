# Part of gmake-toolchain-helper (see README.md). Included by check.mk once for
# each driver whose flags enable LTO, which _TCH_D names, to have LTO keep to
# the code model and the ABI that its flags give.

# The flag that has the linker give LTO an option of LLVM's, used as
# $(call _TCH_LTO_OPTION,option), and expanding to nothing unless LLD runs LTO
# or Clang hands the linker its plugin. Each option is given once, however many
# drivers need it, as LLVM takes it no more than once.
override _TCH_LTO_OPTION = $(filter-out $(LDFLAGS),$(if $(_TCH_LLD_VERSION),-Wl$(TCH_COMMA)-mllvm$(TCH_COMMA)$(1),$(if $(filter 11,$(TCH_$(_TCH_LINK)_IS_CLANG)$(_TCH_LINK_LTO)),-Wl$(TCH_COMMA)-plugin-opt=$(1))))
unexport _TCH_LTO_OPTION

# Check if a Clang leaves something out of LTO objects, used as
# $(call _TCH_LTO_LACKS,name), by its name in the IR, and expanding to 1 if so.
override _TCH_LTO_LACKS = $(filter 1,$(shell $(_TCH_SH) $(call TCH_COMPILE,$(_TCH_D),-S -emit-llvm -o -) | awk '/^; ModuleID/{m=1} /"$(1)"/{c=1} END{print m && !c}'))
unexport _TCH_LTO_LACKS

# Clang 7 and older leave the code model out of LTO objects, which LTO then
# compiles with its default, so give it to LTO, by LLVM's name for it, where
# the IR does not hold it.
ifeq ($(TCH_$(_TCH_D)_IS_CLANG),1)
    override _TCH_D_CODE_MODEL := $(patsubst -mcmodel=%,%,$(lastword $(filter -mcmodel=%,$($(_TCH_D)) $(call _TCH_FLAGS,$(_TCH_D)))))
    ifneq ($(_TCH_D_CODE_MODEL),)
        ifneq ($(call _TCH_LTO_LACKS,Code Model),)
            override _TCH_D_CODE_MODEL := $(patsubst medlow,small,$(patsubst medany,medium,$(patsubst normal,small,$(patsubst extreme,large,$(_TCH_D_CODE_MODEL)))))
            ifeq ($(if $(_TCH_LLD_VERSION),,$(TCH_$(_TCH_LINK)_IS_CLANG)$(_TCH_LINK_LTO)),11)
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
            endif
            override LDFLAGS += $(call _TCH_LTO_OPTION,-code-model=$(_TCH_D_CODE_MODEL))
        endif
    endif

    # Some Clangs leave the ABI out likewise, for the architectures that have
    # these, and no linker mixes what LTO then compiles with the rest. Where
    # the flags give none, it is the one that the driver builds for by
    # default, as its macros say. LTO is also given the extension that the ABI
    # passes floating-point values in, as LLVM 9 ignores it otherwise.
    override _TCH_D_ABI := $(patsubst -mabi=%,%,$(filter -mabi=lp64% -mabi=ilp32%,$(lastword $(filter -mabi=%,$($(_TCH_D)) $(call _TCH_FLAGS,$(_TCH_D))))))
    ifeq ($(_TCH_D_ABI),)
        override _TCH_D_ABI := $(shell $(_TCH_SH) $(call TCH_COMPILE,$(_TCH_D),-dM -E) | awk '$$2 == "__riscv_xlen" || $$2 == "__loongarch_grlen" { x = $$3 } $$2 == "__riscv_float_abi_soft" { k = 1 } $$2 == "__riscv_float_abi_single" { k = 1; f = "f" } $$2 == "__riscv_float_abi_double" { k = 1; f = "d" } $$2 == "__riscv_float_abi_quad" { k = 1; f = "q" } $$2 == "__riscv_abi_rve" { e = 1 } $$2 == "__loongarch_soft_float" { k = 1; f = "s" } $$2 == "__loongarch_single_float" { k = 1; f = "f" } $$2 == "__loongarch_double_float" { k = 1; f = "d" } END { if (x && k) print (x == 64 ? "lp64" : "ilp32") (e ? "e" : f) }')
    endif
    ifneq ($(_TCH_D_ABI),)
        ifneq ($(call _TCH_LTO_LACKS,target-abi),)
            override LDFLAGS += $(call _TCH_LTO_OPTION,-target-abi=$(_TCH_D_ABI))
            ifneq ($(filter %f %d,$(_TCH_D_ABI)),)
                override LDFLAGS += $(call _TCH_LTO_OPTION,-mattr=+$(patsubst lp64%,%,$(patsubst ilp32%,%,$(_TCH_D_ABI))))
            endif
        endif
    endif
endif
