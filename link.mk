# Part of gmake-toolchain-helper (see README.md): TCH_TEST_LINK, with "script"
# or nothing, and the failed-link retry flags, in _TCH_ARG_1 and _TCH_ARG_2.

ifeq ($(_TCH_NAME),)
    $(error TCH_FLAGS must come before TCH_TEST_LINK)
endif
override _TCH_SCRIPT := $(if $(filter script,$(_TCH_ARG_1)),1,0)
override _TCH_RETRY_FLAGS := $(_TCH_ARG_2)

# The build may have added flags since TCH_LINKER gave LTO what Clang gives the
# compiler that it runs, and the retry flags add more, so LTO is given that
# again for the flags as they stand, by $(_TCH_LTO_AGAIN).
override _TCH_LTO_AGAIN = $(if $(_TCH_LTO_TRACK),$(eval override $(_TCH_LDFLAGS_VAR) := $$(filter-out $$(_TCH_LTO_LDFLAGS),$$($(_TCH_LDFLAGS_VAR))))$(eval override _TCH_LTO_LDFLAGS :=)$(foreach _TCH_D,$(_TCH_LTO_DRIVERS),$(eval include $(_TCH_DIR)lto.mk)))
unexport _TCH_LTO_AGAIN
$(_TCH_LTO_AGAIN)

# A test program that cannot be compiled or linked at all tells nothing of the
# linker, as the build's own link fails as well. It is an ELF one.
override _TCH_TEST_ERROR := $(if $(_TCH_LINKS_ELF),$(call _TCH_TEST,,$(_TCH_TEST_TOOLS),$(_TCH_LTO_DRIVERS)))

# Where the test program links wrongly or not at all, as some linkers do with
# code left to linker relaxation to align, it is built with the retry flags
# (e.g. -Wa,-mno-relax -mno-relax), and if it then links correctly, so is the
# build: each compiler is given the first of them that it takes, and if the
# program still does not link, all of them that it takes. Compiling with LTO
# does not assemble, so what a compiler takes is seen by assembling: a -Wa,
# flag where the compiler assembles with it, and any other where it also
# compiles with it. $(call _TCH_RETRY_SET,prefix) gives each compiler the flags
# that it had, with those in the variable that any prefix and its key name,
# and LTO what they give, and $(call _TCH_TEST_RETRY,prefix) then tests as
# _TCH_TEST does, or is NONE where a compiler has none. Where the program then
# links but goes wrong otherwise, that is what is said.
override _TCH_RETRY_SET = $(strip $(foreach d,$(_TCH_DRIVERS),$(eval override $(_TCH_FLAGS_VAR_$(d)) := $$(_TCH_RETRY_WAS_$(d))$(if $(1), $$($(1)$(d))))) $(_TCH_LTO_AGAIN))
override _TCH_TEST_RETRY = $(if $(strip $(foreach d,$(_TCH_DRIVERS),$(if $($(1)$(d)),,$(d)))),NONE,$(call _TCH_RETRY_SET,$(1))$(call _TCH_TEST,,$(_TCH_TEST_TOOLS),$(_TCH_LTO_DRIVERS)))
override _TCH_RETRY_TAKES = $(if $(filter -Wa$(TCH_COMMA)%,$(2)),$(call _TCH_TEST_ASSEMBLES,$(1),$(2)),$(if $(call _TCH_TAKES_FLAG,$(1),$(2)),$(call _TCH_TEST_ASSEMBLES,$(1),$(2))))
unexport _TCH_RETRY_SET _TCH_TEST_RETRY _TCH_RETRY_TAKES
ifneq ($(_TCH_RETRY_FLAGS),)
    ifneq ($(filter WRONG LINK LTO,$(firstword $(_TCH_TEST_ERROR))),)
        $(foreach d,$(_TCH_DRIVERS),$(eval override _TCH_RETRY_WAS_$(d) := $$(call _TCH_FLAGS,$(d))))
        $(foreach d,$(_TCH_DRIVERS),$(eval override _TCH_RETRY_TAKEN_$(d) := $(strip $(foreach f,$(_TCH_RETRY_FLAGS),$(call _TCH_RETRY_TAKES,$(d),$(f))))))
        $(foreach d,$(_TCH_DRIVERS),$(eval override _TCH_RETRY_FIRST_$(d) := $(firstword $(_TCH_RETRY_TAKEN_$(d)))))
        override _TCH_RETRY_ERROR := $(call _TCH_TEST_RETRY,_TCH_RETRY_FIRST_)
        ifneq ($(filter COMPILE_% LINK,$(firstword $(_TCH_RETRY_ERROR))),)
            $(call _TCH_RETRY_SET,)
            $(foreach d,$(_TCH_DRIVERS),$(eval override _TCH_RETRY_ALL_$(d) := $(call _TCH_TEST_ASSEMBLES,$(d),$(_TCH_RETRY_TAKEN_$(d)))))
            ifneq ($(foreach d,$(_TCH_DRIVERS),$(_TCH_RETRY_FIRST_$(d))),$(foreach d,$(_TCH_DRIVERS),$(_TCH_RETRY_ALL_$(d))))
                override _TCH_RETRY_ERROR := $(call _TCH_TEST_RETRY,_TCH_RETRY_ALL_)
            endif
        endif
        ifeq ($(_TCH_RETRY_ERROR),)
            override _TCH_TEST_ERROR :=
        else
            $(call _TCH_RETRY_SET,)
            ifeq ($(filter NONE COMPILE_% LINK,$(firstword $(_TCH_RETRY_ERROR))),)
                override _TCH_TEST_ERROR := $(_TCH_RETRY_ERROR)
            endif
        endif
    endif
endif

ifneq ($(filter-out COMPILE_% LINK,$(firstword $(_TCH_TEST_ERROR))),)
    $(call _TCH_STOP,$(_TCH_TEST_ERROR))
endif
