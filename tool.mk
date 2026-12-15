# Part of gmake-toolchain-helper (see README.md): included by check.mk for each
# variable in TCH_TOOLS, which _TCH_T names, to check its command.

# Commands would then start with a flag, whose "-" make takes for the prefix
# that ignores their failures.
ifeq ($(strip $($(_TCH_T))),)
    $(error $(_TCH_T) is empty)
endif

# Records of the command hold this.
override _TCH_ID_$(_TCH_T) := $(shell { LC_ALL=C $($(_TCH_T)) --version || LC_ALL=C $($(_TCH_T)) -v || LC_ALL=C $($(_TCH_T)) --help; } 2>/dev/null </dev/null | head -n 1)

# A linker is held to the floor of its kind, and other tools of GNU binutils,
# LLVM, or nasm to that of the variable, which the build need not set.
override _TCH_T_BANNER := $(shell { LC_ALL=C $($(_TCH_T)) --version || LC_ALL=C $($(_TCH_T)) -v || LC_ALL=C $($(_TCH_T)) --help; } 2>/dev/null </dev/null | sed -n $(_TCH_PROJECT_VERSION) | head -n 1)
$(foreach v,TCH_MIN_GNU_$(_TCH_T) TCH_MIN_LLVM_$(_TCH_T) TCH_MIN_NASM_$(_TCH_T),$(if $(filter undefined,$(origin $(v))),$(eval $(v) :=)))
override _TCH_T_WORDS := $(_TCH_ID_$(_TCH_T))
override _TCH_T_LINKER := $(if $(filter GNU,$(firstword $(_TCH_T_WORDS))),$(patsubst ld,BFD,$(patsubst gold,GOLD,$(filter ld gold,$(word 2,$(_TCH_T_WORDS))))),$(if $(filter LLD,$(_TCH_T_WORDS)),LLD))
override _TCH_T_MIN := $(if $(_TCH_T_BANNER),$(if $(_TCH_T_LINKER),$(TCH_MIN_LD_$(_TCH_T_LINKER)),$(TCH_MIN_$(firstword $(_TCH_T_BANNER))_$(_TCH_T))))
override _TCH_T_NAME := $(if $(filter BFD,$(_TCH_T_LINKER)),GNU ld,$(if $(filter GOLD,$(_TCH_T_LINKER)),gold of binutils,$(if $(filter LLD,$(_TCH_T_LINKER)),LLD,$(patsubst NASM,nasm,$(patsubst GNU,GNU binutils,$(firstword $(_TCH_T_BANNER)))))))
override _TCH_T_IS := The $(_TCH_T) command $($(_TCH_T)) is $(if $(_TCH_T_LINKER)$(filter NASM,$(firstword $(_TCH_T_BANNER))),,of )$(_TCH_T_NAME) $(word 2,$(_TCH_T_BANNER))
ifeq ($(_TCH_T_MIN),none)
    $(error $(_TCH_T_IS), which this build does not work with)
endif
ifneq ($(call _TCH_IS_OLDER,$(word 2,$(_TCH_T_BANNER)),$(_TCH_T_MIN)),)
    $(error $(_TCH_T_IS): this build needs $(_TCH_T_NAME) $(_TCH_T_MIN) or later)
endif
