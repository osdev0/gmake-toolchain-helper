# Part of gmake-toolchain-helper (see README.md). Included after check.mk, once
# the flags are final, it checks that the linker links correctly, as some link
# wrongly without failing, and that the build's other commands take what it
# links.

ifeq ($(origin _TCH_LLD_VERSION),undefined)
    $(error check.mk must be included before link.mk)
endif

# A test program that cannot be compiled or linked at all tells nothing of the
# linker, as the build's own link fails as well.
override _TCH_TEST_ERROR := $(call _TCH_TEST,,$(_TCH_TEST_TOOLS),$(_TCH_LTO_DRIVERS))
override _TCH_T := $(firstword $(_TCH_TEST_ERROR))
override _TCH_TEST_ERROR := $(wordlist 2,$(words $(_TCH_TEST_ERROR)),$(_TCH_TEST_ERROR))
ifeq ($(_TCH_T),TEST)
    $(error The toolchain checks cannot run: $(_TCH_TEST_ERROR))
endif
ifeq ($(_TCH_T),WRONG)
    override _TCH_TEST_HINT := $(if $(findstring misaligns,$(_TCH_TEST_ERROR)),$(call TCH_DRIVER_HAS_COMPILE_FLAG,$(_TCH_LINK),-mno-relax))
    $(error The linker links a test program wrongly: $(_TCH_TEST_ERROR)$(if $(_TCH_TEST_HINT),: use another linker$(_TCH_COMMA) or compile with $(_TCH_TEST_HINT)))
endif
ifeq ($(_TCH_T),LTO)
    $(error LTO does not work with this compiler and linker: $(_TCH_TEST_ERROR))
endif
ifneq ($(filter $(_TCH_T),$(_TCH_TEST_TOOLS)),)
    $(error The $(_TCH_T) command $($(_TCH_T)) does not take what the linker links: $(_TCH_TEST_ERROR))
endif
