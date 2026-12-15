# Part of gmake-toolchain-helper (see README.md): TCH_FLAGS, with what is
# built, the architecture, the Clang triple, the architecture macro, and the
# architecture flags in _TCH_ARG_1 to _TCH_ARG_5.

ifeq ($(_TCH_DRIVERS),)
    $(error TCH_TOOLCHAIN must come before TCH_FLAGS)
endif
ifneq ($(_TCH_NAME),)
    $(error TCH_FLAGS can only come once)
endif
ifeq ($(_TCH_ARG_1),)
    $(error TCH_FLAGS needs what is built)
endif
override _TCH_NAME := $(_TCH_ARG_1)
override _TCH_ARCH := $(_TCH_ARG_2)
override _TCH_TRIPLE := $(_TCH_ARG_3)
override _TCH_MACRO := $(_TCH_ARG_4)
override _TCH_ARCH_FLAGS := $(_TCH_ARG_5)

$(foreach _TCH_D,$(_TCH_DRIVERS),$(eval include $(_TCH_DIR)driver.mk))

# The test program of TCH_TEST_LINK is an ELF one, and the linker checks are
# about how GNU ld, gold, and LLD link ELF objects.
override _TCH_LINKS_ELF := $(if $(filter ELF,$(_TCH_FORMAT_$(_TCH_LINK))),1)

# Have Clang link with the linker that TCH_TOOLCHAIN names, where it links and
# the flags pick none. Compiler flags are linked with too, for LTO, so keep
# Clang from warning of those that go unused.
ifeq ($(_TCH_LD_VAR)$(_TCH_IS_CLANG_$(_TCH_LINK)),yes)
    ifeq ($(filter -fuse-ld=% --ld-path=%,$(call _TCH_CC,$(_TCH_LINK)) $(call _TCH_FLAGS,$(_TCH_LINK)) $(_TCH_LDFLAGS)),)
        ifneq ($(_TCH_CLANG_LD),)
            override $(_TCH_LDFLAGS_VAR) := \
                -fuse-ld=$(_TCH_CLANG_LD) \
                $(_TCH_LDFLAGS)
        endif
    endif
    override $(_TCH_LDFLAGS_VAR) += -Wno-unused-command-line-argument
endif
