# Part of gmake-toolchain-helper (see README.md). Included after init.mk,
# once the build has added its own flags, it checks that each driver works
# with them, and the linker with the driver that links, and says why they
# do not, and gives Clang its target.

ifeq ($(origin _TCH_GIVEN_LDFLAGS),undefined)
    $(error init.mk must be included before check.mk)
endif

# The variables the user set that pick the compilers, named when one
# cannot be found.
override _TCH_PICKED_BY := $(strip $(foreach v,$(TCH_SELECTORS),$(if $(filter-out default file undefined,$(origin $(v))),$(v)=$($(v)))))

$(foreach _TCH_D,$(TCH_DRIVERS),$(eval include $(_TCH_DIR)driver.mk))

# Have Clang link with LLD unless the linker flags pick another linker.
ifeq ($(TCH_$(_TCH_LINK)_IS_CLANG),1)
    override LDFLAGS := \
        -fuse-ld=lld \
        $(LDFLAGS)
endif

# Some drivers ignore -fuse-ld on some targets, so look for the name of the
# linker asked for in the banner of the one that runs, on each use.
override _TCH_FUSE_LD := $(lastword $(filter -fuse-ld=%,$(call _TCH_FLAGS,$(_TCH_LINK)) $(LDFLAGS)))
# The name is the part after any target, as in aarch64-linux-ld.bfd, and
# before any version, as in ld.lld-18.
override _TCH_FUSE_LD_WORDS := $(subst -, ,$(notdir $(patsubst -fuse-ld=%,%,$(_TCH_FUSE_LD))))
override _TCH_FUSE_LD_NAME := $(patsubst ld.%,%,$(firstword $(filter ld ld.%,$(_TCH_FUSE_LD_WORDS)) $(_TCH_FUSE_LD_WORDS)))
# GNU ld calls itself ld, not bfd.
override _TCH_LD_BANNER_NAME := $(patsubst bfd,ld,$(_TCH_FUSE_LD_NAME))
override _TCH_LD_VERSION = $(shell LC_ALL=C $(_TCH_LINK_COMMAND) -Wl,--version 2>/dev/null | head -n 1)
override _TCH_RUNS_FUSE_LD = $(shell ! printf '%s\n' '$(subst ',,$(_TCH_LD_VERSION))' | grep -qiE '(^|[^[:alnum:]])$(_TCH_LD_BANNER_NAME)([^[:alnum:]]|$$)'; echo $$?)

# The flags that make Clang link for another target, if it needs them.
override _TCH_LINK_TARGET_FLAGS :=

ifeq ($(TCH_$(_TCH_LINK)_IS_CLANG),1)
    # Clang hands freestanding links over to another compiler driver on
    # some targets. Look for the linker flags being passed on as they
    # are, which a linker Clang runs itself would be given translated,
    # as the driver it picks need not be named "gcc" at all. The check
    # is made again below, so it runs on each use.
    override _TCH_LINKS_VIA_DRIVER = $(shell ! $(_TCH_LINK_COMMAND) -Wl,--version $(_TCH_PRINT_COMMANDS) 2>&1 | grep '^ "' | tail -n 1 | grep -q -- '-Wl,'; echo $$?)

    # If it does, or runs another linker, as Clang 10 and older do for
    # RISC-V, link as for Linux on the same architecture, where Clang itself
    # runs the linker asked for, and keep that target's configuration files
    # out. The flag is looked for by compiling, as linking is not checked
    # yet.
    ifneq ($(_TCH_LINKS_VIA_DRIVER)$(_TCH_RUNS_FUSE_LD),01)
        override _TCH_LINK_TARGET_FLAGS := \
            -target $(firstword $(subst -, ,$(shell $($(_TCH_LINK)) -dumpmachine 2>/dev/null)))-linux-gnu \
            $(call TCH_DRIVER_HAS_COMPILE_FLAG,$(_TCH_LINK),--no-default-config)
        override LDFLAGS := \
            $(LDFLAGS) \
            $(_TCH_LINK_TARGET_FLAGS)

        # Check that this worked, as the linker flags would otherwise
        # reach a compiler driver that knows nothing of them, or another
        # linker. If no linker runs at all, the check below says why.
        ifeq ($(_TCH_LINKS_VIA_DRIVER),1)
            $(error The compiler $(_TCH_COMMAND_$(_TCH_LINK)) still hands the link over to another compiler driver)
        endif
        ifneq ($(_TCH_LD_VERSION),)
            ifneq ($(_TCH_RUNS_FUSE_LD),1)
                $(error The compiler $(_TCH_COMMAND_$(_TCH_LINK)) still ignores $(_TCH_FUSE_LD) and runs another linker: $(_TCH_LD_VERSION))
            endif
        endif
    endif
endif

# The same for linking, once Clang has a linker it can run. If the linker
# does not work, find out whether it fails even with just the flags that
# pick it, or whether LTO or the given LDFLAGS are at fault.
override _TCH_FLAGS_LINK_ERROR := $(call _TCH_LINK_ERROR,$(call _TCH_FLAGS,$(_TCH_LINK)) $(LDFLAGS))
ifneq ($(_TCH_FLAGS_LINK_ERROR),)
    override _TCH_BARE_LINK_ERROR := $(call _TCH_LINK_ERROR,$(_TCH_LINK_TARGET_FLAGS) $(_TCH_FUSE_LD) -nostdlib)
    ifneq ($(_TCH_BARE_LINK_ERROR),)
        ifneq ($(filter -fuse-ld=%,$(_TCH_GIVEN_FLAGS_$(_TCH_LINK)) $(_TCH_GIVEN_LDFLAGS)),)
            $(error The linker $(_TCH_FUSE_LD) picks does not work: $(_TCH_BARE_LINK_ERROR))
        else
            # LLD links for every architecture, so it cannot be run.
            ifeq ($(TCH_$(_TCH_LINK)_IS_CLANG),1)
                $(error Clang links with LLD but cannot run it: $(_TCH_BARE_LINK_ERROR))
            else
                $(error The linker does not work: $(_TCH_BARE_LINK_ERROR))
            endif
        endif
    endif
    ifeq ($(TCH_$(_TCH_LINK)_LTO),1)
        ifeq ($(call _TCH_LINK_ERROR,$(call _TCH_FLAGS,$(_TCH_LINK)) $(LDFLAGS) -fno-lto),)
            $(error LTO does not work with this compiler and linker: $(_TCH_FLAGS_LINK_ERROR))
        endif
    endif
    ifneq ($(_TCH_GIVEN_LDFLAGS),)
        ifeq ($(call _TCH_LINK_ERROR,$(call _TCH_FLAGS,$(_TCH_LINK)) $(filter-out $(_TCH_GIVEN_LDFLAGS),$(LDFLAGS))),)
            $(error The linker does not work with the given LDFLAGS: $(_TCH_FLAGS_LINK_ERROR))
        endif
    endif
    $(error The linker does not work: $(_TCH_FLAGS_LINK_ERROR))
endif

# Check that the linker asked for is the one that runs, in any case.
ifneq ($(_TCH_FUSE_LD),)
    ifneq ($(_TCH_RUNS_FUSE_LD),1)
        $(error The compiler $(_TCH_COMMAND_$(_TCH_LINK)) ignores $(_TCH_FUSE_LD) and runs another linker: $(_TCH_LD_VERSION))
    endif
endif

# Check the LTO objects of each driver whose flags enable LTO against the
# linker, the driver that links, and whether it hands the linker a plugin.
override _TCH_LTO_DRIVERS := $(foreach d,$(TCH_DRIVERS),$(if $(filter 1,$(TCH_$(d)_LTO)),$(d)))
ifneq ($(_TCH_LTO_DRIVERS),)
    override _TCH_LLD_MAJOR := $(shell printf '%s\n' '$(subst ',,$(_TCH_LD_VERSION))' | sed -n 's/.*LLD \([0-9][0-9]*\).*/\1/p')
    override _TCH_LINK_MAJOR := $(call _TCH_MAJOR,$(_TCH_LINK))
    override _TCH_LD_PLUGIN := $(shell ! $(_TCH_LINK_COMMAND) -Wl,--version $(_TCH_PRINT_COMMANDS) 2>&1 | grep '^ ' | tail -n 1 | grep -qE ' "?-plugin"? '; echo $$?)
    $(foreach _TCH_D,$(_TCH_LTO_DRIVERS),$(eval include $(_TCH_DIR)lto.mk))
endif
