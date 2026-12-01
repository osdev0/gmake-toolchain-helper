# Part of gmake-toolchain-helper (see README.md). Included after check.mk, once
# the flags are final, it checks that the linker links correctly, as some link
# wrongly without failing.

ifeq ($(origin _TCH_LLD_VERSION),undefined)
    $(error check.mk must be included before link.mk)
endif

override _TCH_TEST_ERROR := $(call _TCH_TEST,)
# A test program that cannot be compiled tells nothing of the linker.
ifeq ($(firstword $(_TCH_TEST_ERROR)),COMPILE)
    override _TCH_TEST_ERROR :=
endif
ifneq ($(_TCH_TEST_ERROR),)
    override _TCH_T := $(firstword $(_TCH_TEST_ERROR))
    override _TCH_TEST_ERROR := $(wordlist 2,$(words $(_TCH_TEST_ERROR)),$(_TCH_TEST_ERROR))
    ifeq ($(_TCH_T),MKTEMP)
        $(error The toolchain checks cannot make a temporary directory: $(_TCH_TEST_ERROR))
    endif
    ifeq ($(_TCH_T),LINK)
        override _TCH_TEST_HINT := $(if $(findstring misaligns,$(_TCH_TEST_ERROR)),$(call TCH_DRIVER_HAS_COMPILE_FLAG,$(_TCH_LINK),-mno-relax))
        $(error The linker does not link a test program correctly: $(_TCH_TEST_ERROR)$(if $(_TCH_TEST_HINT),: use another linker$(_TCH_COMMA) or compile with $(_TCH_TEST_HINT)))
    endif
endif
