# Part of gmake-toolchain-helper (see README.md): included by linker.mk for
# each compiler whose flags enable LTO, which _TCH_D names, to have LTO keep to
# the code model and the ABI that its flags give.

# $(call _TCH_LTO_GIVE,option) is what has the linker give LTO an option of
# LLVM's, where LLD runs LTO or Clang links and hands the linker its plugin,
# and $(call _TCH_LTO_ADD,option) adds it, once, however many compilers need
# it, as LLVM takes it no more than once.
override _TCH_LTO_GIVE = $(if $(_TCH_LLD_VERSION),$(if $(_TCH_LD_VAR),-mllvm=$(1),-Wl$(TCH_COMMA)-mllvm$(TCH_COMMA)$(1)),$(if $(_TCH_LD_VAR),,$(if $(filter yes1,$(_TCH_IS_CLANG_$(_TCH_LINK))$(call _TCH_LTO,$(_TCH_LINK_COMMAND))),-Wl$(TCH_COMMA)-plugin-opt=$(1))))
override _TCH_LTO_ADD = $(if $(filter-out $(_TCH_LDFLAGS),$(1)),$(eval override $(_TCH_LDFLAGS_VAR) += $(1)))
unexport _TCH_LTO_GIVE _TCH_LTO_ADD

# $(call _TCH_LTO_LACKS,name) is 1 if Clang leaves what the IR names so out of
# LTO objects.
override _TCH_LTO_LACKS = $(filter 1,$(shell $(_TCH_SH) $(call _TCH_COMPILE,$(_TCH_D),-S -emit-llvm -o -,) | awk '/^; ModuleID/{m=1} /"$(1)"/{c=1} END{print m && !c}'))
unexport _TCH_LTO_LACKS

# Clang 7 and older leave the code model out of LTO objects, which LTO then
# compiles with its default, so give it to LTO, by LLVM's name for it, where
# the IR does not hold it.
ifeq ($(_TCH_IS_CLANG_$(_TCH_D)),yes)
    override _TCH_D_CODE_MODEL := $(patsubst -mcmodel=%,%,$(lastword $(filter -mcmodel=%,$(call _TCH_CC,$(_TCH_D)) $(call _TCH_FLAGS,$(_TCH_D)))))
    ifneq ($(_TCH_D_CODE_MODEL),)
        ifneq ($(call _TCH_LTO_LACKS,Code Model),)
            override _TCH_D_CODE_MODEL := $(patsubst medlow,small,$(patsubst medany,medium,$(patsubst normal,small,$(patsubst extreme,large,$(_TCH_D_CODE_MODEL)))))
            # The plugin of Clang 6 leaves out a code model other than its
            # default, so that what then does not fit fails to link, but for
            # gold before 2.27, which truncates it without failing.
            ifeq ($(_TCH_LD_KIND)$(_TCH_LD_VAR),GOLD)
                ifneq ($(filter-out small,$(_TCH_D_CODE_MODEL)),)
                    ifneq ($(filter 6.%,$(_TCH_VERSION_$(_TCH_LINK))),)
                        ifeq ($(_TCH_IS_CLANG_$(_TCH_LINK))$(call _TCH_LTO,$(_TCH_LINK_COMMAND)),yes1)
                            ifneq ($(call _TCH_IS_OLDER,$(word 2,$(_TCH_LD_IS)),2.27),)
                                $(error LTO with Clang 6 through gold $(word 2,$(_TCH_LD_IS)) builds for the small code model instead, which gold before 2.27 links wrongly without failing: link with LLD, or build without LTO)
                            endif
                        endif
                    endif
                endif
            endif
            $(call _TCH_LTO_ADD,$(call _TCH_LTO_GIVE,-code-model=$(_TCH_D_CODE_MODEL)))
        endif
    endif

    # Some Clangs leave the ABI out likewise, for the architectures that have
    # these, and no linker mixes what LTO then compiles with the rest. Where
    # the flags give none, it is the one that the compiler builds for by
    # default, as its macros say. LTO is also given the extension that the ABI
    # passes floating-point values in, as LLVM 9 ignores it otherwise.
    override _TCH_D_ABI := $(patsubst -mabi=%,%,$(filter -mabi=lp64% -mabi=ilp32%,$(lastword $(filter -mabi=%,$(call _TCH_CC,$(_TCH_D)) $(call _TCH_FLAGS,$(_TCH_D))))))
    ifeq ($(_TCH_D_ABI),)
        override _TCH_D_ABI := $(shell $(_TCH_SH) $(call _TCH_COMPILE,$(_TCH_D),-dM -E,) | awk '$$2 == "__riscv_xlen" || $$2 == "__loongarch_grlen" { x = $$3 } $$2 == "__riscv_float_abi_soft" { k = 1 } $$2 == "__riscv_float_abi_single" { k = 1; f = "f" } $$2 == "__riscv_float_abi_double" { k = 1; f = "d" } $$2 == "__riscv_float_abi_quad" { k = 1; f = "q" } $$2 == "__riscv_abi_rve" { e = 1 } $$2 == "__loongarch_soft_float" { k = 1; f = "s" } $$2 == "__loongarch_single_float" { k = 1; f = "f" } $$2 == "__loongarch_double_float" { k = 1; f = "d" } END { if (x && k) print (x == 64 ? "lp64" : "ilp32") (e ? "e" : f) }')
    endif
    ifneq ($(_TCH_D_ABI),)
        ifneq ($(call _TCH_LTO_LACKS,target-abi),)
            $(call _TCH_LTO_ADD,$(call _TCH_LTO_GIVE,-target-abi=$(_TCH_D_ABI)))
            ifneq ($(filter %f %d,$(_TCH_D_ABI)),)
                $(call _TCH_LTO_ADD,$(call _TCH_LTO_GIVE,-mattr=+$(patsubst lp64%,%,$(patsubst ilp32%,%,$(_TCH_D_ABI)))))
            endif
        endif
    endif
endif
