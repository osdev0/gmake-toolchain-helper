# Part of gmake-toolchain-helper (see README.md): TCH_LINKER, with the minimum
# LLD, GNU ld, and gold in _TCH_ARG_1 to _TCH_ARG_3.

ifeq ($(_TCH_NAME),)
    $(error TCH_FLAGS must come before TCH_LINKER)
endif

ifeq ($(_TCH_LD_VAR),)
    # Clang's --ld-path wins over any -fuse-ld.
    override _TCH_LD_PICKS = $(filter -fuse-ld=% --ld-path=%,$(_TCH_LINK_COMMAND))
    override _TCH_FUSE_LD = $(filter -fuse-ld=%,$(lastword $(or $(filter --ld-path=%,$(_TCH_LD_PICKS)),$(_TCH_LD_PICKS))))

    # Some compilers ignore -fuse-ld on some targets, so look for the name of
    # the linker asked for, without any target or version (as in
    # aarch64-linux-ld.bfd or ld.lld-18), in the banner of the one that runs.
    # GNU ld calls itself ld, not bfd.
    override _TCH_FUSE_LD_WORDS = $(subst -, ,$(notdir $(patsubst -fuse-ld=%,%,$(_TCH_FUSE_LD))))
    override _TCH_FUSE_LD_NAME = $(patsubst bfd,ld,$(patsubst ld.%,%,$(firstword $(filter ld ld.%,$(_TCH_FUSE_LD_WORDS)) $(_TCH_FUSE_LD_WORDS))))

    # The banner is asked of the linker itself, found in the commands that the
    # compiler prints (after collect2's version for GCC, quoted for Clang), as
    # one too old for what the compiler passes fails before giving one, or
    # else of the link.
    override _TCH_LD_VERSION = $(shell $(_TCH_SH) ld=$$($(call _TCH_LINK_NOTHING,$(_TCH_LINK_COMMAND)) -v 2>&1 </dev/null | sed -n -e '/^collect2 version /{' -e n -e 's/^ *\([^ ]*\).*/\1/p' -e q -e '}' -e 's/^ "\([^"]*\)".*/\1/p' | tail -n 1); { test -n "$$ld" && LC_ALL=C "$$ld" --version </dev/null || $(call _TCH_LINK_NOTHING,$(_TCH_LINK_COMMAND)) </dev/null; } 2>/dev/null | head -n 1)
    override _TCH_RUNS_LD_NAMED = $(if $(1),$(shell $(_TCH_SH) ! printf '%s\n' '$(subst ','\'',$(_TCH_LD_VERSION))' | grep -qiE '(^|[^[:alnum:]])$(1)([^[:alnum:]]|$$)'; echo $$?),1)

    # A path can have any name, and ld is LLD on some systems, so look for what
    # it prints itself, if it runs, and for the name only if it is not a path.
    override _TCH_FUSE_LD_COMMAND = $(filter /% ld,$(patsubst -fuse-ld=%,%,$(_TCH_FUSE_LD)))
    override _TCH_FUSE_LD_BANNER = $(if $(_TCH_FUSE_LD_COMMAND),$(shell LC_ALL=C $(_TCH_FUSE_LD_COMMAND) --version 2>/dev/null </dev/null | head -n 1))
    override _TCH_RUNS_FUSE_LD = $(if $(if $(_TCH_FUSE_LD_BANNER),$(if $(call _TCH_DIFFER,$(_TCH_FUSE_LD_BANNER),$(_TCH_LD_VERSION)),,1)),1,$(if $(and $(filter /%,$(_TCH_FUSE_LD_COMMAND)),$(_TCH_FUSE_LD_BANNER)),0,$(call _TCH_RUNS_LD_NAMED,$(_TCH_FUSE_LD_NAME))))

    ifeq ($(_TCH_IS_CLANG_$(_TCH_LINK)),yes)
        # Clang hands freestanding links over to another compiler driver on
        # some targets, which need not be named "gcc", so look for the linker
        # flags being passed on as they are, rather than translated for a
        # linker.
        override _TCH_LINKS_VIA_DRIVER = $(shell $(_TCH_SH) ! $(_TCH_LINK_COMMAND) -Wl,--version $(_TCH_PRINT_COMMANDS) 2>&1 | grep '^ "' | tail -n 1 | grep -q -- '-Wl,'; echo $$?)

        # If it does, or runs another linker, as Clang 10 and older do for
        # RISC-V, link as for Linux on the same architecture, where Clang runs
        # the linker asked for itself, without that target's configuration
        # files. The flag is probed by compiling, as Clang does not link right
        # yet.
        ifneq ($(_TCH_LINKS_VIA_DRIVER)$(_TCH_RUNS_FUSE_LD),01)
            override $(_TCH_LDFLAGS_VAR) := \
                $(_TCH_LDFLAGS) \
                -target $(firstword $(subst -, ,$(shell $(call _TCH_CC,$(_TCH_LINK)) $(_TCH_CLANG_$(_TCH_LINK)) -dumpmachine 2>/dev/null)))-linux-gnu \
                $(call _TCH_TAKES_FLAG,$(_TCH_LINK),--no-default-config)

            # The linker flags would otherwise reach a compiler driver that
            # knows nothing of them.
            ifeq ($(_TCH_LINKS_VIA_DRIVER),1)
                $(error $(_TCH_COMMAND_$(_TCH_LINK)) still hands the link over to another compiler driver)
            endif
        endif
    endif
    override _TCH_LD_BANNER := $(_TCH_LD_VERSION)
else
    override _TCH_LD_BANNER := $(shell LC_ALL=C $($(_TCH_LD_VAR)) --version 2>/dev/null </dev/null | head -n 1)
endif

# The build relies on how GNU ld, gold, and LLD link ELF objects. A linker that
# prints no banner is left to TCH_TEST_LINK.
override _TCH_LD_IS := $(shell printf '%s\n' '$(subst ','\'',$(_TCH_LD_BANNER))' | sed -n $(_TCH_PROJECT_VERSION) | head -n 1)
override _TCH_LD_KIND := $(filter LD GOLD LLD,$(firstword $(_TCH_LD_IS)))
ifeq ($(_TCH_LINKS_ELF)$(if $(_TCH_LD_BANNER),1)$(_TCH_LD_KIND),11)
    $(error $(_TCH_LD_NAME) is not GNU ld, gold, or LLD, but $(_TCH_LD_BANNER))
endif
override _TCH_LLD_VERSION := $(if $(filter LLD,$(_TCH_LD_KIND)),$(word 2,$(_TCH_LD_IS)))
ifneq ($(_TCH_LD_KIND),)
    $(call _TCH_FLOOR,$(_TCH_LD_NAME) is $(call _TCH_KIND_NAME,$(_TCH_LD_KIND)) $(word 2,$(_TCH_LD_IS)),$(_TCH_LD_KIND),$(word 2,$(_TCH_LD_IS)),$(if $(filter LLD,$(_TCH_LD_KIND)),$(_TCH_ARG_1),$(if $(filter LD,$(_TCH_LD_KIND)),$(_TCH_ARG_2),$(_TCH_ARG_3))),$(_TCH_NAME))
endif

ifeq ($(_TCH_LD_VAR),)
    ifneq ($(_TCH_LD_BANNER),)
        ifneq ($(_TCH_FUSE_LD),)
            ifneq ($(_TCH_RUNS_FUSE_LD),1)
                $(error $(_TCH_COMMAND_$(_TCH_LINK)) ignores $(_TCH_FUSE_LD) and runs another linker: $(_TCH_LD_BANNER))
            endif
        endif
    endif
endif

# Give LTO what some Clangs leave out of LTO objects, which TCH_TEST_LINK gives
# again for the flags as they then stand.
override _TCH_LTO_TRACK := 1
override _TCH_LTO_LDFLAGS :=
$(foreach _TCH_D,$(_TCH_LTO_DRIVERS),$(eval include $(_TCH_DIR)lto.mk))
