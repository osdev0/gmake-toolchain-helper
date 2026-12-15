# Part of gmake-toolchain-helper (see README.md): included by toolchain.mk for
# each compiler, which _TCH_D names, to tell GCC from Clang, and refuse others,
# and those older than the base.

# Commands would then start with a flag, whose "-" make takes for the prefix
# that ignores their failures.
ifeq ($(strip $(call _TCH_CC,$(_TCH_D))),)
    $(error $(_TCH_VAR_$(_TCH_D)) is empty)
endif

override _TCH_COMMAND_$(_TCH_D) := $(call _TCH_CC,$(_TCH_D))
override _TCH_GIVEN_$(_TCH_D) := $(call _TCH_FLAGS,$(_TCH_D))
override _TCH_CLANG_$(_TCH_D) :=
override _TCH_IS_CLANG_$(_TCH_D) := $(if $(filter 0,$(shell $(_TCH_SH) $(call _TCH_CC,$(_TCH_D)) --version 2>/dev/null | grep -q '^Target: '; echo $$?)),yes,no)
override TCH_$(_TCH_VAR_$(_TCH_D))_IS_CLANG := $(_TCH_IS_CLANG_$(_TCH_D))
override _TCH_KIND_$(_TCH_D) := $(if $(filter yes,$(_TCH_IS_CLANG_$(_TCH_D))),CLANG,GCC)

# Records of the compiler hold this, so that one replaced counts as changed.
override _TCH_ID_$(_TCH_VAR_$(_TCH_D)) := $(shell LC_ALL=C $(call _TCH_CC,$(_TCH_D)) --version 2>/dev/null </dev/null | head -n 1)

# The version is taken without the flags, which the compiler may be too old
# for.
override _TCH_D_WHY := $(shell $(_TCH_SH) out=$$(LC_ALL=C $(call _TCH_CC,$(_TCH_D)) -dM -E -x $(_TCH_LANG_$(_TCH_D)) /dev/null 2>&1 >/dev/null </dev/null) || { $(_TCH_WHY_FAILED); })
ifneq ($(_TCH_D_WHY),)
    $(error $(_TCH_COMMAND_$(_TCH_D)) does not work: $(_TCH_D_WHY))
endif
override _TCH_VERSION_$(_TCH_D) := $(shell $(call _TCH_CC,$(_TCH_D)) -dM -E -x $(_TCH_LANG_$(_TCH_D)) /dev/null 2>/dev/null </dev/null | awk '$$2=="$(if $(filter yes,$(_TCH_IS_CLANG_$(_TCH_D))),__clang_major__,__GNUC__)"{a=$$3} $$2=="$(if $(filter yes,$(_TCH_IS_CLANG_$(_TCH_D))),__clang_minor__,__GNUC_MINOR__)"{b=$$3} END{if(a!="")print a"."b}')
ifeq ($(_TCH_VERSION_$(_TCH_D)),)
    $(error $(_TCH_COMMAND_$(_TCH_D)) is neither GCC nor Clang)
endif
$(call _TCH_FLOOR,$(_TCH_COMMAND_$(_TCH_D)) is $(call _TCH_KIND_NAME,$(_TCH_KIND_$(_TCH_D))) $(_TCH_VERSION_$(_TCH_D)),$(_TCH_KIND_$(_TCH_D)),$(_TCH_VERSION_$(_TCH_D)),,)
