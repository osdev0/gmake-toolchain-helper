# Part of gmake-toolchain-helper (see README.md): included by linker.mk and
# link.mk for each compiler whose flags enable LTO, which _TCH_D names, to
# give LTO what some Clangs leave out of their LTO objects, adding it to the
# linker flags, and to _TCH_LTO_LDFLAGS.

# $(call _TCH_LTO_GIVE,option) is what has the linker give LTO an option of
# LLVM's, where LLD runs LTO or Clang links and hands the linker its plugin,
# and $(call _TCH_LTO_ADD,option) adds it, once, however many compilers need
# it, as LLVM takes it no more than once.
override _TCH_LTO_GIVE = $(if $(_TCH_LLD_VERSION),$(if $(_TCH_LD_VAR),-mllvm=$(1),-Wl$(TCH_COMMA)-mllvm$(TCH_COMMA)$(1)),$(if $(_TCH_LD_VAR),,$(if $(filter yes1,$(_TCH_IS_CLANG_$(_TCH_LINK))$(call _TCH_LTO,$(_TCH_LINK_COMMAND))),-Wl$(TCH_COMMA)-plugin-opt=$(1))))
override _TCH_LTO_ADD = $(if $(filter-out $(_TCH_LDFLAGS),$(1)),$(eval override $(_TCH_LDFLAGS_VAR) += $(1))$(eval override _TCH_LTO_LDFLAGS += $(1)))
unexport _TCH_LTO_GIVE _TCH_LTO_ADD

# $(call _TCH_LTO_LACKS,name) is 1 if the IR that Clang writes for LTO lacks a
# name, such as "Code Model".
override _TCH_LTO_LACKS = $(filter 1,$(shell $(_TCH_SH) $(call _TCH_COMPILE,$(_TCH_D),-S -emit-llvm -o -,) | awk '/^; ModuleID/{m=1} /"$(1)"/{c=1} END{print m && !c}'))
unexport _TCH_LTO_LACKS

# What Clang gives the compiler that it runs, under LLVM's names, which LTO is
# given too where the IR lacks it: code-model=<name>, target-abi=<name>, and
# mattr=<feature> for each feature of the target.
ifeq ($(_TCH_IS_CLANG_$(_TCH_D)),yes)
    override _TCH_D_GIVEN := $(shell $(_TCH_SH) $(call _TCH_RUN,$(_TCH_D),$(call _TCH_FLAGS,$(_TCH_D)),,$(_TCH_PRINT_COMMANDS) -c -o /dev/null) 2>&1 | awk '/"-cc1"/ { for (i = 1; i <= NF; i++) { gsub(/"/, "", $$i); a[i] = $$i } for (i = 1; i <= NF; i++) { if (a[i] ~ /^-mcmodel=/) print "code-model=" substr(a[i], 10); else if (a[i] == "-mcode-model") print "code-model=" a[i + 1]; else if (a[i] == "-target-abi") print "target-abi=" a[i + 1]; else if (a[i] == "-target-feature") print "mattr=" a[i + 1] } }')

    # Clang 7 and older leave the code model out of LTO objects, which LTO then
    # compiles with its default.
    override _TCH_D_CODE_MODEL := $(patsubst code-model=%,%,$(filter code-model=%,$(_TCH_D_GIVEN)))
    ifneq ($(_TCH_D_CODE_MODEL),)
        ifneq ($(call _TCH_LTO_LACKS,Code Model),)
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

    # Some Clangs leave the ABI out likewise, and no linker mixes what LTO then
    # compiles with the rest. LLVM 9, one of them, also ignores the features of
    # the target that the IR gives, compiling for none (e.g. dividing through
    # calls to a runtime), so LTO is given those too.
    ifneq ($(filter target-abi=%,$(_TCH_D_GIVEN)),)
        ifneq ($(call _TCH_LTO_LACKS,target-abi),)
            $(foreach o,$(filter target-abi=% mattr=%,$(_TCH_D_GIVEN)),$(call _TCH_LTO_ADD,$(call _TCH_LTO_GIVE,-$(o))))
        endif
    endif
endif
