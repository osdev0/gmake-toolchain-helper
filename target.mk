# Part of gmake-toolchain-helper (see README.md). Included by init.mk once for
# each driver, which _TCH_D names, to tell Clang from GCC, and to give it its
# target if it is Clang, which the macros then probe it for.

override _TCH_COMMAND_$(_TCH_D) := $($(_TCH_D))

# Check if the compiler is Clang. One that cannot be found is reported by
# driver.mk.
override TCH_$(_TCH_D)_IS_CLANG := $(shell $(_TCH_SH) ! $($(_TCH_D)) --version 2>/dev/null | grep -q '^Target: '; echo $$?)

# What the compiler says it is, which records of it hold, so that it is
# recorded as changed when it is replaced.
override _TCH_ID_$(_TCH_D) := $(shell LC_ALL=C $($(_TCH_D)) --version 2>/dev/null </dev/null | head -n 1)

# The target that Clang is given, or nothing for other compilers. It is not
# appended, as a driver given on the command line would then keep a reference
# to it, which the next driver changes.
override _TCH_TARGET_$(_TCH_D) := $(if $(filter 1,$(TCH_$(_TCH_D)_IS_CLANG)),$(TCH_CLANG_TARGET))
ifneq ($(_TCH_TARGET_$(_TCH_D)),)
    override $(_TCH_D) := \
        $($(_TCH_D)) \
        -target $(_TCH_TARGET_$(_TCH_D))
endif
