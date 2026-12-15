# Part of gmake-toolchain-helper (see README.md): included by flags.mk for each
# compiler, which _TCH_D names, to give Clang its target, and check that the
# compiler works with the flags, targets the architecture, and emits objects of
# the format.

ifeq ($(_TCH_IS_CLANG_$(_TCH_D)),yes)
    ifneq ($(_TCH_TRIPLE),)
        override _TCH_CLANG_$(_TCH_D) := -target $(_TCH_TRIPLE)
        override $(_TCH_FLAGS_VAR_$(_TCH_D)) := \
            $(_TCH_CLANG_$(_TCH_D)) \
            $(call _TCH_FLAGS,$(_TCH_D))
    endif
endif

# Where the compiler does not work with the flags, tell whether the compiler,
# its target, or the flags given are at fault, rather than the build's own.
override _TCH_D_ERROR := $(call _TCH_COMPILE_ERROR,$(_TCH_D),$(call _TCH_FLAGS,$(_TCH_D)),,/dev/null)
override _TCH_D_MACRO_FLAGS := $(call _TCH_FLAGS,$(_TCH_D))
ifneq ($(_TCH_D_ERROR),)
    override _TCH_D_WHY := $(call _TCH_COMPILE_ERROR,$(_TCH_D),$(_TCH_CLANG_$(_TCH_D)),,/dev/null)
    ifneq ($(_TCH_D_WHY),)
        ifneq ($(_TCH_CLANG_$(_TCH_D)),)
            $(error $(_TCH_COMMAND_$(_TCH_D)) cannot compile for $(_TCH_TRIPLE): $(_TCH_D_WHY))
        endif
        $(error $(_TCH_COMMAND_$(_TCH_D)) does not work: $(_TCH_D_WHY))
    endif
    override _TCH_D_WHY := $(call _TCH_COMPILE_ERROR,$(_TCH_D),$(_TCH_CLANG_$(_TCH_D)) $(_TCH_GIVEN_$(_TCH_D)),,/dev/null)
    ifneq ($(_TCH_D_WHY),)
        $(error $(_TCH_COMMAND_$(_TCH_D)) does not work with the given $(_TCH_FLAGS_VAR_$(_TCH_D)): $(_TCH_D_WHY))
    endif
    # Keep the architecture flags, alone where the flags given clash with
    # them, as -mcmodel=medium does with -m32.
    override _TCH_D_MACRO_FLAGS := $(_TCH_CLANG_$(_TCH_D)) $(_TCH_GIVEN_$(_TCH_D))
    ifneq ($(_TCH_ARCH_FLAGS),)
        override _TCH_D_MACRO_FLAGS += $(_TCH_ARCH_FLAGS)
        ifneq ($(call _TCH_COMPILE_ERROR,$(_TCH_D),$(_TCH_D_MACRO_FLAGS),,/dev/null),)
            override _TCH_D_MACRO_FLAGS := $(_TCH_CLANG_$(_TCH_D)) $(_TCH_ARCH_FLAGS)
        endif
    endif
endif

# Checked with the flags that work, as some pick the architecture.
ifneq ($(_TCH_MACRO),)
    ifeq ($(call _TCH_DEFINES,$(_TCH_D),$(_TCH_MACRO),$(_TCH_D_MACRO_FLAGS)),)
        override _TCH_D_MACHINE := $(shell $(call _TCH_CC,$(_TCH_D)) $(_TCH_CLANG_$(_TCH_D)) $(_TCH_GIVEN_$(_TCH_D)) -dumpmachine 2>/dev/null)
        override _TCH_D_HINT := $(if $(filter no,$(_TCH_IS_CLANG_$(_TCH_D))),$(if $(_TCH_HINT),: $(_TCH_HINT)))
        $(error $(_TCH_COMMAND_$(_TCH_D)) $(if $(_TCH_D_MACHINE),targets $(_TCH_D_MACHINE) and not,does not target) $(_TCH_ARCH)$(_TCH_D_HINT))
    endif
endif
ifneq ($(_TCH_D_ERROR),)
    $(error $(_TCH_COMMAND_$(_TCH_D)) does not take the flags $(_TCH_NAME) is built with: $(_TCH_D_ERROR))
endif

# Go by an object that the compiler writes, as Clang before 17 does not define
# __ELF__ for all ELF targets, and say why where it writes none, as one
# compiles for LTO without the code generator of the target.
override _TCH_FORMAT_$(_TCH_D) := $(call _TCH_OBJECT_FORMAT,$(_TCH_D))
ifneq ($(_TCH_FORMAT),)
    ifneq ($(_TCH_FORMAT_$(_TCH_D)),$(_TCH_FORMAT))
        ifeq ($(_TCH_FORMAT_$(_TCH_D)),)
            $(error $(_TCH_COMMAND_$(_TCH_D)) cannot compile without LTO for $(_TCH_NAME): $(call _TCH_COMPILE_ERROR,$(_TCH_D),$(call _TCH_FLAGS,$(_TCH_D)),-fno-lto,/dev/null))
        endif
        ifeq ($(_TCH_FORMAT_$(_TCH_D)),unknown)
            $(error $(_TCH_COMMAND_$(_TCH_D)) does not emit $(_TCH_FORMAT) objects for $(_TCH_NAME))
        endif
        $(error $(_TCH_COMMAND_$(_TCH_D)) emits $(_TCH_FORMAT_$(_TCH_D)) objects for $(_TCH_NAME), not $(_TCH_FORMAT) ones)
    endif
endif
