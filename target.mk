# Part of gmake-toolchain-helper (see README.md): included by init.mk for each
# driver, which _TCH_D names, to tell Clang from GCC, and give Clang its target
# before the macros probe it.

override _TCH_COMMAND_$(_TCH_D) := $($(_TCH_D))

override TCH_$(_TCH_D)_IS_CLANG := $(shell $(_TCH_SH) ! $($(_TCH_D)) --version 2>/dev/null | grep -q '^Target: '; echo $$?)

# Records of the compiler hold this, so that one replaced counts as changed.
override _TCH_ID_$(_TCH_D) := $(shell LC_ALL=C $($(_TCH_D)) --version 2>/dev/null </dev/null | head -n 1)

# The target is not appended, as a driver given on the command line would then
# keep a reference to it, which the next driver changes.
override _TCH_TARGET_$(_TCH_D) := $(if $(filter 1,$(TCH_$(_TCH_D)_IS_CLANG)),$(TCH_CLANG_TARGET))
ifneq ($(_TCH_TARGET_$(_TCH_D)),)
    override $(_TCH_D) := \
        $($(_TCH_D)) \
        -target $(_TCH_TARGET_$(_TCH_D))
endif
