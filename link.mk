# Part of gmake-toolchain-helper (see README.md). Included after check.mk, once
# the flags are final, it checks that the linker links correctly, as some link
# wrongly without failing, and that the build's other commands take what it
# links.

ifeq ($(origin _TCH_LLD_VERSION),undefined)
    $(error check.mk must be included before link.mk)
endif

# A test program that cannot be compiled or linked at all tells nothing of the
# linker, as the build's own link fails as well. The test program is an ELF
# one, so builds of other formats are not checked.
override _TCH_TEST_ERROR := $(if $(_TCH_LINKS_ELF),$(call _TCH_TEST,,$(_TCH_TEST_TOOLS),$(_TCH_LTO_DRIVERS),))

# Some linkers misalign or do not link code that is left to linker relaxation
# to align, so where the test program is linked wrongly or not at all, build it
# without relaxation, and if it then links correctly, build with the same. Each
# driver is given -Wa,-mno-relax if it assembles with that, which keeps the
# assembler from relaxing what the driver compiles as well as what it
# assembles, without the linker being given --no-relax, which old ones do not
# know, or else -mno-relax, and if the program still does not link, both. What
# a driver takes is only seen where it assembles, as compiling with LTO does
# not, so the program is compiled by each driver, with LTO and without,
# assembled with the flags, and linked with those of the driver that links, as
# the build is, by $(call _TCH_TEST_UNRELAXED,prefix), where the flags of each
# driver are in the variable that the prefix and the driver name, expanding to
# what $(call _TCH_TEST) does, or to COMPILE where a driver has none. Where the
# program then links, but goes wrong otherwise, that is what is said.
override _TCH_TEST_UNRELAXED = $(if $(strip $(foreach d,$(TCH_DRIVERS),$(if $($(1)$(d)),,$(d)))),COMPILE,$(call _TCH_TEST,$($(1)$(_TCH_LINK)),$(_TCH_TEST_TOOLS),$(_TCH_LTO_DRIVERS),$(1)))
ifneq ($(filter WRONG LINK LTO,$(firstword $(_TCH_TEST_ERROR))),)
    $(foreach d,$(TCH_DRIVERS),$(eval override _TCH_NO_RELAX_$(d) := $(or $(call _TCH_TEST_ASSEMBLES,$(d),-Wa$(TCH_COMMA)-mno-relax),$(if $(call TCH_DRIVER_HAS_COMPILE_FLAG,$(d),-mno-relax),$(call _TCH_TEST_ASSEMBLES,$(d),-mno-relax)))))
    override _TCH_NO_RELAX := _TCH_NO_RELAX_
    override _TCH_UNRELAXED_ERROR := $(call _TCH_TEST_UNRELAXED,_TCH_NO_RELAX_)
    ifneq ($(filter COMPILE LINK,$(firstword $(_TCH_UNRELAXED_ERROR))),)
        $(foreach d,$(TCH_DRIVERS),$(eval override _TCH_NO_RELAX_BOTH_$(d) := $(if $(call TCH_DRIVER_HAS_COMPILE_FLAG,$(d),-mno-relax),$(call _TCH_TEST_ASSEMBLES,$(d),-mno-relax -Wa$(TCH_COMMA)-mno-relax))))
        ifneq ($(filter-out $(foreach d,$(TCH_DRIVERS),$(_TCH_NO_RELAX_$(d))),$(foreach d,$(TCH_DRIVERS),$(_TCH_NO_RELAX_BOTH_$(d)))),)
            override _TCH_NO_RELAX := _TCH_NO_RELAX_BOTH_
            override _TCH_UNRELAXED_ERROR := $(call _TCH_TEST_UNRELAXED,_TCH_NO_RELAX_BOTH_)
        endif
    endif
    ifeq ($(_TCH_UNRELAXED_ERROR),)
        $(foreach d,$(TCH_DRIVERS),$(eval override $(_TCH_FLAGS_VAR_$(d)) += $($(_TCH_NO_RELAX)$(d))))
        override _TCH_TEST_ERROR :=
    else ifeq ($(filter COMPILE LINK,$(firstword $(_TCH_UNRELAXED_ERROR))),)
        override _TCH_TEST_ERROR := $(_TCH_UNRELAXED_ERROR)
    endif
endif

override _TCH_T := $(firstword $(_TCH_TEST_ERROR))
override _TCH_TEST_ERROR := $(wordlist 2,$(words $(_TCH_TEST_ERROR)),$(_TCH_TEST_ERROR))
ifeq ($(_TCH_T),TEST)
    $(error The toolchain checks cannot run: $(_TCH_TEST_ERROR))
endif
ifeq ($(_TCH_T),WRONG)
    $(error The linker links a test program wrongly: $(_TCH_TEST_ERROR))
endif
ifeq ($(_TCH_T),LTO)
    $(error LTO does not work with this compiler and linker: $(_TCH_TEST_ERROR))
endif
ifneq ($(filter $(_TCH_T),$(_TCH_TEST_TOOLS)),)
    $(error The $(_TCH_T) command $($(_TCH_T)) does not take what the linker links: $(_TCH_TEST_ERROR))
endif
