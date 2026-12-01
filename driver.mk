# Part of gmake-toolchain-helper (see README.md). Included by check.mk once for
# each driver, which _TCH_D names, to check it.

# Check that the compiler can be found, as the checks below would otherwise
# blame something else, naming what picked it if not its own variable.
ifneq ($(call _TCH_NOT_FOUND,$(_TCH_D)),)
    $(error The compiler$(if $(strip $($(_TCH_D))), $($(_TCH_D)))$(if $(filter default file,$(origin $(_TCH_D))),$(if $(_TCH_PICKED_BY), (picked by $(_TCH_PICKED_BY)))) was not found$(if $(strip $($(_TCH_D))),,$(_TCH_COMMA) as $(_TCH_D) is empty))
endif

# Check if the compiler or its flags enable LTO.
override TCH_$(_TCH_D)_LTO := $(call _TCH_LTO,$($(_TCH_D)) $(call _TCH_FLAGS,$(_TCH_D)))

# Check that the compiler is not too old for the build.
override _TCH_D_NAME := $(if $(filter 1,$(TCH_$(_TCH_D)_IS_CLANG)),Clang,GCC)
override _TCH_D_MIN := $(if $(filter 1,$(TCH_$(_TCH_D)_IS_CLANG)),$(TCH_MIN_CLANG),$(TCH_MIN_GCC))
ifneq ($(_TCH_D_MIN),)
    override _TCH_D_VERSION := $(call _TCH_VERSION,$(_TCH_D))
    ifneq ($(call _TCH_IS_OLDER,$(_TCH_D_VERSION),$(_TCH_D_MIN)),)
        $(error The compiler $(_TCH_COMMAND_$(_TCH_D)) is $(_TCH_D_NAME) $(_TCH_D_VERSION): this build needs $(_TCH_D_NAME) $(_TCH_D_MIN) or later)
    endif
endif

# Check that the compiler works with its flags, as the checks below would
# otherwise blame a missing feature. If it does not, find out whether the
# compiler itself, the given flags, the architecture it targets, or the build's
# own flags are at fault.
override _TCH_D_FLAGS_ERROR := $(call _TCH_COMPILE_ERROR,$(_TCH_D),$(call _TCH_FLAGS,$(_TCH_D)))
ifeq ($(_TCH_D_FLAGS_ERROR),)
    override _TCH_D_WORKING_FLAGS := $(call _TCH_FLAGS,$(_TCH_D))
else
    override _TCH_D_BARE_ERROR := $(call _TCH_COMPILE_ERROR,$(_TCH_D),)
    ifneq ($(_TCH_D_BARE_ERROR),)
        ifneq ($(_TCH_TARGET_$(_TCH_D)),)
            $(error The compiler $(_TCH_COMMAND_$(_TCH_D)) cannot compile for $(_TCH_TARGET_$(_TCH_D)): $(_TCH_D_BARE_ERROR))
        else
            $(error The compiler $(_TCH_COMMAND_$(_TCH_D)) does not work: $(_TCH_D_BARE_ERROR))
        endif
    endif
    override _TCH_D_GIVEN_ERROR := $(call _TCH_COMPILE_ERROR,$(_TCH_D),$(_TCH_GIVEN_FLAGS_$(_TCH_D)))
    ifneq ($(_TCH_D_GIVEN_ERROR),)
        $(error The compiler $(_TCH_COMMAND_$(_TCH_D)) does not work with the given $(_TCH_FLAGS_VAR_$(_TCH_D)): $(_TCH_D_GIVEN_ERROR))
    endif
    override _TCH_D_WORKING_FLAGS := $(_TCH_GIVEN_FLAGS_$(_TCH_D))
    # Keep the build's own flags that pick the architecture, alone where the
    # given flags clash with them, as -mcmodel=medium does with -m32.
    ifneq ($(TCH_TARGET_FLAGS),)
        override _TCH_D_WORKING_FLAGS := $(_TCH_GIVEN_FLAGS_$(_TCH_D)) $(TCH_TARGET_FLAGS)
        ifneq ($(call _TCH_COMPILE_ERROR,$(_TCH_D),$(_TCH_D_WORKING_FLAGS)),)
            override _TCH_D_WORKING_FLAGS := $(TCH_TARGET_FLAGS)
        endif
    endif
endif
# Check the macro for the architecture with the flags that work, as some select
# the architecture.
ifneq ($(TCH_TARGET_MACRO),)
    ifeq ($(call _TCH_DEFINES,$(_TCH_D),$(TCH_TARGET_MACRO),$(_TCH_D_WORKING_FLAGS)),)
        # Named with the given flags, as some pick the target, like Clang's
        # --target.
        override _TCH_D_MACHINE := $(shell $($(_TCH_D)) $(_TCH_GIVEN_FLAGS_$(_TCH_D)) -dumpmachine 2>/dev/null)
        $(error The compiler $(_TCH_COMMAND_$(_TCH_D)) $(if $(_TCH_D_MACHINE),targets $(_TCH_D_MACHINE) and not,does not target) $(or $(TCH_ARCH),the architecture to build for)$(if $(TCH_CROSS_HINT),: $(TCH_CROSS_HINT)))
    endif
endif
ifneq ($(_TCH_D_FLAGS_ERROR),)
    # The given flags work alone, so if the build's own do too, they clash, and
    # the given ones are at fault.
    ifeq ($(call _TCH_COMPILE_ERROR,$(_TCH_D),$(call _TCH_ADDED,$(call _TCH_FLAGS,$(_TCH_D)),$(_TCH_GIVEN_FLAGS_$(_TCH_D)))),)
        $(error The compiler $(_TCH_COMMAND_$(_TCH_D)) does not work with the given $(_TCH_FLAGS_VAR_$(_TCH_D)): $(_TCH_D_FLAGS_ERROR))
    endif
    $(error The compiler $(_TCH_COMMAND_$(_TCH_D)) does not take the flags this build adds: $(_TCH_D_FLAGS_ERROR))
endif

# Check that the compiler emits ELF objects. Go by the macro for ELF targets,
# as GNU as cannot write an object to standard output. A target that Clang is
# given is taken to be ELF, as before version 17 it did not define the macro
# for all of them.
ifeq ($(_TCH_TARGET_$(_TCH_D)),)
    ifeq ($(call _TCH_DEFINES,$(_TCH_D),__ELF__,$(call _TCH_FLAGS,$(_TCH_D))),)
        $(error The compiler $(_TCH_COMMAND_$(_TCH_D)) does not emit ELF objects)
    endif
endif
