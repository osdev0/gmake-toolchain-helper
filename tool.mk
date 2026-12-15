# Part of gmake-toolchain-helper (see README.md): TCH_TOOL, with the variable,
# what needs it, and the minimums in _TCH_T, _TCH_T_WHAT, and _TCH_T_MINIMUMS,
# which TCH_TOOLCHAIN also includes for each of its commands with no minimums.

# Commands would then start with a flag, whose "-" make takes for the prefix
# that ignores their failures.
ifeq ($(strip $($(_TCH_T))),)
    $(error $(_TCH_T) is empty)
endif

# Records of the command hold this, so that one replaced counts as changed.
override _TCH_ID_$(_TCH_T) := $(shell { LC_ALL=C $($(_TCH_T)) --version || LC_ALL=C $($(_TCH_T)) -v || LC_ALL=C $($(_TCH_T)) --help; } 2>/dev/null </dev/null | head -n 1)

# $(call _TCH_MINIMUM_OF,kind,minimums) is the minimum given for a kind, in
# words in pairs (e.g. "GNU 2.38 LLVM 8"), or nothing.
override _TCH_MINIMUM_OF = $(if $(2),$(if $(filter $(1),$(firstword $(2))),$(word 2,$(2)),$(call _TCH_MINIMUM_OF,$(1),$(wordlist 3,$(words $(2)),$(2)))))

override _TCH_T_IS := $(call _TCH_TOOL_VERSION,$($(_TCH_T)))
ifneq ($(_TCH_T_IS),)
    $(call _TCH_FLOOR,$($(_TCH_T)) is $(call _TCH_KIND_OF,$(firstword $(_TCH_T_IS))) $(word 2,$(_TCH_T_IS)),$(firstword $(_TCH_T_IS)),$(word 2,$(_TCH_T_IS)),$(call _TCH_MINIMUM_OF,$(firstword $(_TCH_T_IS)),$(_TCH_T_MINIMUMS)),$(_TCH_T_WHAT))
endif
