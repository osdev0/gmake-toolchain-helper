# Part of gmake-toolchain-helper (see README.md): included by check.mk for each
# driver, which _TCH_D names, to check it.

# Commands would then start with a flag, whose "-" make takes for the prefix
# that ignores their failures.
ifeq ($(strip $($(_TCH_D))),)
    $(error $(_TCH_D) is empty)
endif

override TCH_$(_TCH_D)_LTO := $(call _TCH_LTO,$($(_TCH_D)) $(call _TCH_FLAGS,$(_TCH_D)))

# The checks cannot vouch for compilers other than GCC and Clang. One that does
# not run at all says so itself.
override _TCH_D_VERSION := $(call _TCH_VERSION,$(_TCH_D))
ifeq ($(_TCH_D_VERSION),)
    ifneq ($(shell $(_TCH_SH) $(_TCH_COMMAND_$(_TCH_D)) -dM -E -x $(_TCH_LANG_$(_TCH_D)) /dev/null >/dev/null 2>&1 </dev/null && echo 1),)
        $(error The compiler $(_TCH_COMMAND_$(_TCH_D)) is neither GCC nor Clang)
    endif
endif

override _TCH_D_NAME := $(if $(filter 1,$(TCH_$(_TCH_D)_IS_CLANG)),Clang,GCC)
override _TCH_D_OTHER := $(if $(filter 1,$(TCH_$(_TCH_D)_IS_CLANG)),GCC,Clang)
override _TCH_D_MIN := $(TCH_MIN_$(call _TCH_UPPER,$(_TCH_D_NAME)))
override _TCH_D_OTHER_MIN := $(filter-out none,$(TCH_MIN_$(call _TCH_UPPER,$(_TCH_D_OTHER))))
ifeq ($(_TCH_D_MIN),none)
    $(error The compiler $(_TCH_COMMAND_$(_TCH_D)) is $(_TCH_D_NAME), $(if $(_TCH_D_OTHER_MIN),but this build needs $(_TCH_D_OTHER) $(_TCH_D_OTHER_MIN) or later,which this build does not work with))
endif
ifneq ($(call _TCH_IS_OLDER,$(_TCH_D_VERSION),$(_TCH_D_MIN)),)
    $(error The compiler $(_TCH_COMMAND_$(_TCH_D)) is $(_TCH_D_NAME) $(_TCH_D_VERSION): this build needs $(_TCH_D_NAME) $(_TCH_D_MIN) or later)
endif

# GNU as is asked for its banner on its own, as one too old for what the
# compiler passes fails before giving one. It is found in the commands that the
# compiler lists, quoted or not, as "as" or "gas", maybe after a target, as
# several systems, such as OpenBSD, name GNU binutils with a g before them.
# Clang assembles itself unless told not to, which its own floor covers.
# Linkers and the other tools are known by their banners, whatever their names.
ifneq ($(TCH_MIN_DRIVER_GNU_AS),)
    override _TCH_D_AS_COMMAND := $(shell $(_TCH_SH) $(call _TCH_RUN,$(_TCH_D),$(call _TCH_FLAGS,$(_TCH_D)),,$(_TCH_PRINT_COMMANDS)) -c -o /dev/null 2>&1 </dev/null | sed -n -e 's/^ "\([^"]*\)".*/\1/p' -e t -e 's/^ \([^ ]*\).*/\1/p' | grep -E '(^|/)([^/]*-)?g?as$$' | head -n 1)
    override _TCH_D_AS := $(if $(_TCH_D_AS_COMMAND),$(shell LC_ALL=C '$(subst ',,$(_TCH_D_AS_COMMAND))' --version 2>/dev/null </dev/null | sed -n $(_TCH_PROJECT_VERSION) | head -n 1))
    ifeq ($(firstword $(_TCH_D_AS)),GNU)
        ifeq ($(TCH_MIN_DRIVER_GNU_AS),none)
            $(error The assembler that the compiler $(_TCH_COMMAND_$(_TCH_D)) runs is GNU as $(word 2,$(_TCH_D_AS)), which this build does not work with)
        endif
        ifneq ($(call _TCH_IS_OLDER,$(word 2,$(_TCH_D_AS)),$(TCH_MIN_DRIVER_GNU_AS)),)
            $(error The assembler that the compiler $(_TCH_COMMAND_$(_TCH_D)) runs is GNU as $(word 2,$(_TCH_D_AS)): this build needs GNU as $(TCH_MIN_DRIVER_GNU_AS) or later)
        endif
    endif
endif

# A compiler that is not given a target, as Clang is, is checked by its
# macros, with all the flags, or else with those of the build's that pick the
# architecture, as one that does not take the others says so itself.
ifeq ($(_TCH_TARGET_$(_TCH_D))$(call _TCH_DEFINES,$(_TCH_D),__GNUC__,),__GNUC__)
    override _TCH_D_MACRO_FLAGS := $(if $(call _TCH_DEFINES,$(_TCH_D),__GNUC__,$(call _TCH_FLAGS,$(_TCH_D))),$(call _TCH_FLAGS,$(_TCH_D)),$(TCH_TARGET_FLAGS))
    ifneq ($(TCH_TARGET_MACRO),)
        ifeq ($(call _TCH_DEFINES,$(_TCH_D),$(TCH_TARGET_MACRO),$(_TCH_D_MACRO_FLAGS)),)
            override _TCH_D_MACHINE := $(shell $($(_TCH_D)) -dumpmachine 2>/dev/null)
            $(error The compiler $(_TCH_COMMAND_$(_TCH_D)) $(if $(_TCH_D_MACHINE),targets $(_TCH_D_MACHINE) and not,does not target) $(or $(TCH_ARCH),the architecture to build for)$(if $(TCH_CROSS_HINT),: $(TCH_CROSS_HINT)))
        endif
    endif
endif

# The format is read off an object, as Clang before 17 does not define __ELF__
# for all ELF targets. A compiler that does not compile says why itself.
override _TCH_FORMAT_$(_TCH_D) := $(call _TCH_OBJECT_FORMAT,$(_TCH_D))
ifneq ($(TCH_FORMAT),)
    ifneq ($(filter-out $(TCH_FORMAT),$(_TCH_FORMAT_$(_TCH_D))),)
        $(error The compiler $(_TCH_COMMAND_$(_TCH_D)) $(if $(filter unknown,$(_TCH_FORMAT_$(_TCH_D))),does not emit $(TCH_FORMAT) objects,emits $(_TCH_FORMAT_$(_TCH_D)) objects$(TCH_COMMA) not $(TCH_FORMAT) ones))
    endif
endif
