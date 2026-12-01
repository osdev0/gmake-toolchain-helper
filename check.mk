# Part of gmake-toolchain-helper (see README.md). Included after init.mk, once
# the build has added its own flags, it checks that each driver works with
# them, and the linker with the driver that links, and says why they do not.

ifeq ($(origin _TCH_GIVEN_LDFLAGS),undefined)
    $(error init.mk must be included before check.mk)
endif

# The variables the user set that pick the compilers, named when one cannot be
# found.
override _TCH_PICKED_BY := $(strip $(foreach v,$(TCH_SELECTORS),$(if $(filter-out default file undefined,$(origin $(v))),$(v)=$($(v)))))

$(foreach _TCH_D,$(TCH_DRIVERS),$(eval include $(_TCH_DIR)driver.mk))
$(foreach _TCH_T,$(TCH_TOOLS),$(eval include $(_TCH_DIR)tool.mk))

# The flag that picks the linker, which is --ld-path, of Clang's, over any
# -fuse-ld. Have Clang link with LLD if there is none.
override _TCH_LD_FLAGS := $(filter -fuse-ld=% --ld-path=%,$(_TCH_LINK_COMMAND))
override _TCH_PICKS_LD := $(lastword $(or $(filter --ld-path=%,$(_TCH_LD_FLAGS)),$(_TCH_LD_FLAGS)))
override _TCH_DEFAULT_LD :=
ifeq ($(TCH_$(_TCH_LINK)_IS_CLANG)$(_TCH_PICKS_LD),1)
    override _TCH_DEFAULT_LD := -fuse-ld=lld
    override LDFLAGS := \
        $(_TCH_DEFAULT_LD) \
        $(LDFLAGS)
endif

# Compiler flags are linked with too, for LTO, so keep Clang from warning of
# those that go unused.
ifeq ($(TCH_$(_TCH_LINK)_IS_CLANG),1)
    override LDFLAGS += -Wno-unused-command-line-argument
endif

# Some drivers ignore -fuse-ld on some targets, so look for the name of the
# linker asked for in the banner of the one that runs, on each use.
override _TCH_FUSE_LD := $(filter -fuse-ld=%,$(_TCH_PICKS_LD) $(_TCH_DEFAULT_LD))
# The name is the part after any target, as in aarch64-linux-ld.bfd, and before
# any version, as in ld.lld-18.
override _TCH_FUSE_LD_WORDS := $(subst -, ,$(notdir $(patsubst -fuse-ld=%,%,$(_TCH_FUSE_LD))))
override _TCH_FUSE_LD_NAME := $(patsubst ld.%,%,$(firstword $(filter ld ld.%,$(_TCH_FUSE_LD_WORDS)) $(_TCH_FUSE_LD_WORDS)))
# GNU ld calls itself ld, not bfd.
override _TCH_LD_BANNER_NAME := $(patsubst bfd,ld,$(_TCH_FUSE_LD_NAME))
override _TCH_LD_VERSION_OF = $(shell $(call _TCH_LINK_NOTHING,$(1)) 2>/dev/null | head -n 1)
override _TCH_LD_VERSION = $(call _TCH_LD_VERSION_OF,$(_TCH_LINK_COMMAND))
override _TCH_RUNS_LD_NAMED = $(if $(1),$(shell $(_TCH_SH) ! printf '%s\n' '$(subst ',,$(_TCH_LD_VERSION))' | grep -qiE '(^|[^[:alnum:]])$(1)([^[:alnum:]]|$$)'; echo $$?),1)
# A path can have any name, and ld is LLD on some systems, so look for what it
# prints itself, if it runs, and for the name only if it is not a path.
override _TCH_FUSE_LD_COMMAND := $(filter /% ld,$(patsubst -fuse-ld=%,%,$(_TCH_FUSE_LD)))
override _TCH_FUSE_LD_BANNER := $(if $(_TCH_FUSE_LD_COMMAND),$(shell LC_ALL=C $(_TCH_FUSE_LD_COMMAND) --version 2>/dev/null </dev/null | head -n 1))
override _TCH_RUNS_LD_LIKE = $(if $(subst x$(1),,x$(2))$(subst x$(2),,x$(1)),,1)
override _TCH_RUNS_FUSE_LD = $(if $(if $(_TCH_FUSE_LD_BANNER),$(call _TCH_RUNS_LD_LIKE,$(_TCH_FUSE_LD_BANNER),$(_TCH_LD_VERSION))),1,$(if $(and $(filter /%,$(_TCH_FUSE_LD_COMMAND)),$(_TCH_FUSE_LD_BANNER)),0,$(call _TCH_RUNS_LD_NAMED,$(_TCH_LD_BANNER_NAME))))
unexport _TCH_LD_VERSION_OF _TCH_LD_VERSION _TCH_RUNS_LD_NAMED _TCH_RUNS_LD_LIKE _TCH_RUNS_FUSE_LD

# The flags that make Clang link for another target, if it needs them.
override _TCH_LINK_TARGET_FLAGS :=

ifeq ($(TCH_$(_TCH_LINK)_IS_CLANG),1)
    # Clang hands freestanding links over to another compiler driver on some
    # targets. Look for the linker flags being passed on as they are, which a
    # linker Clang runs itself would be given translated, as the driver it
    # picks need not be named "gcc" at all. The check is made again below, so
    # it runs on each use.
    override _TCH_LINKS_VIA_DRIVER = $(shell $(_TCH_SH) ! $(_TCH_LINK_COMMAND) -Wl,--version $(_TCH_PRINT_COMMANDS) 2>&1 | grep '^ "' | tail -n 1 | grep -q -- '-Wl,'; echo $$?)
    unexport _TCH_LINKS_VIA_DRIVER

    # If it does, or runs another linker, as Clang 10 and older do for RISC-V,
    # link as for Linux on the same architecture, where Clang itself runs the
    # linker asked for, and keep that target's configuration files out. The
    # flag is looked for by compiling, as linking is not checked yet.
    ifneq ($(_TCH_LINKS_VIA_DRIVER)$(_TCH_RUNS_FUSE_LD),01)
        override _TCH_LINK_TARGET_FLAGS := \
            -target $(firstword $(subst -, ,$(shell $($(_TCH_LINK)) -dumpmachine 2>/dev/null)))-linux-gnu \
            $(call TCH_DRIVER_HAS_COMPILE_FLAG,$(_TCH_LINK),--no-default-config)
        override LDFLAGS := \
            $(LDFLAGS) \
            $(_TCH_LINK_TARGET_FLAGS)

        # Check that this worked, as the linker flags would otherwise reach a
        # compiler driver that knows nothing of them, or another linker. If no
        # linker runs at all, the check below says why.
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

# Check that the linker is a supported one, going by its banner, and not too
# old for the build, whose flags it may be too old to take. One that prints no
# banner even without them is checked below.
override _TCH_LD_BANNER := $(or $(_TCH_LD_VERSION),$(call _TCH_LD_VERSION_OF,$($(_TCH_LINK)) $(_TCH_LINK_TARGET_FLAGS) $(_TCH_DEFAULT_LD) -nostdlib $(call _TCH_PROBE_FLAGS,$(_TCH_GIVEN_FLAGS_$(_TCH_LINK)) $(_TCH_GIVEN_LDFLAGS)) $(_TCH_PICKS_LD)))
override _TCH_LLD_VERSION := $(shell printf '%s\n' '$(subst ',,$(_TCH_LD_BANNER))' | sed -n 's/.*LLD \([0-9][0-9.]*\).*/\1/p')
ifeq ($(_TCH_LLD_VERSION)$(shell $(_TCH_SH) printf '%s\n' '$(subst ',,$(_TCH_LD_BANNER))' | grep -qE '^(GNU (ld|gold) |$$)'; echo $$?),1)
    $(error The linker is not GNU ld, gold, or LLD, but $(_TCH_LD_BANNER))
endif
ifneq ($(call _TCH_IS_OLDER,$(_TCH_LLD_VERSION),$(TCH_MIN_LLD)),)
    $(error The linker is LLD $(_TCH_LLD_VERSION): this build needs LLD $(TCH_MIN_LLD) or later)
endif

# Check that linking works, once Clang has a linker it can run. If the linker
# does not work, find out whether it fails even with just the flags that pick
# it, or whether LTO, the given flags, or the build's own are at fault.
override _TCH_LINK_LTO := $(call _TCH_LTO,$(_TCH_LINK_COMMAND))
override _TCH_FLAGS_LINK_ERROR := $(call _TCH_LINK_ERROR,$(call _TCH_FLAGS,$(_TCH_LINK)) $(LDFLAGS))
ifneq ($(_TCH_FLAGS_LINK_ERROR),)
    override _TCH_BARE_LINK_ERROR := $(call _TCH_LINK_ERROR,$(_TCH_LINK_TARGET_FLAGS) $(_TCH_PICKS_LD) $(_TCH_DEFAULT_LD) -nostdlib)
    ifneq ($(_TCH_BARE_LINK_ERROR),)
        ifneq ($(_TCH_PICKS_LD),)
            $(error The linker $(_TCH_PICKS_LD) picks does not work: $(_TCH_BARE_LINK_ERROR))
        else
            # LLD links for every architecture, so it cannot be run.
            ifeq ($(TCH_$(_TCH_LINK)_IS_CLANG),1)
                $(error Clang links with LLD but cannot run it: $(_TCH_BARE_LINK_ERROR))
            else
                $(error The linker does not work: $(_TCH_BARE_LINK_ERROR))
            endif
        endif
    endif
    ifeq ($(_TCH_LINK_LTO),1)
        ifeq ($(call _TCH_LINK_ERROR,$(call _TCH_FLAGS,$(_TCH_LINK)) $(LDFLAGS) -fno-lto),)
            $(error LTO does not work with this compiler and linker: $(_TCH_FLAGS_LINK_ERROR))
        endif
    endif
    override _TCH_GIVEN_LINK_ERROR := $(call _TCH_LINK_ERROR,$(_TCH_LINK_TARGET_FLAGS) $(_TCH_DEFAULT_LD) -nostdlib $(_TCH_GIVEN_FLAGS_$(_TCH_LINK)) $(_TCH_GIVEN_LDFLAGS))
    override _TCH_NOT_GIVEN_LDFLAGS := $(_TCH_LINK_TARGET_FLAGS) $(_TCH_PICKS_LD) $(_TCH_DEFAULT_LD) -nostdlib $(_TCH_GIVEN_FLAGS_$(_TCH_LINK))
    # If both the given flags and the build's own work alone, they clash, and
    # the given ones are at fault.
    ifeq ($(_TCH_GIVEN_LINK_ERROR),)
        override _TCH_ADDED_LDFLAGS := $(call _TCH_ADDED,$(LDFLAGS),$(_TCH_GIVEN_LDFLAGS)) $(_TCH_PICKS_LD)
        ifneq ($(call _TCH_LINK_ERROR,$(call _TCH_ADDED,$(call _TCH_FLAGS,$(_TCH_LINK)),$(_TCH_GIVEN_FLAGS_$(_TCH_LINK))) $(_TCH_ADDED_LDFLAGS)),)
            $(error The linker does not take the flags this build adds: $(_TCH_FLAGS_LINK_ERROR))
        endif
        override _TCH_GIVEN_LINK_ERROR := $(_TCH_FLAGS_LINK_ERROR)
        override _TCH_NOT_GIVEN_LDFLAGS := $(call _TCH_FLAGS,$(_TCH_LINK)) $(_TCH_ADDED_LDFLAGS)
    endif
    ifneq ($(call _TCH_LINK_ERROR,$(_TCH_NOT_GIVEN_LDFLAGS)),)
        $(error The linker does not work with the given $(_TCH_FLAGS_VAR_$(_TCH_LINK)): $(_TCH_GIVEN_LINK_ERROR))
    endif
    $(error The linker does not work with the given LDFLAGS: $(_TCH_GIVEN_LINK_ERROR))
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
    override _TCH_LLD_MAJOR := $(firstword $(subst ., ,$(_TCH_LLD_VERSION)))
    override _TCH_LINK_MAJOR := $(call _TCH_MAJOR,$(_TCH_LINK))
    override _TCH_LD_PLUGIN := $(shell $(_TCH_SH) ! $(_TCH_LINK_COMMAND) -Wl,--version $(_TCH_PRINT_COMMANDS) 2>&1 | grep '^ ' | tail -n 1 | grep -qE ' "?-plugin"? '; echo $$?)
    $(foreach _TCH_D,$(_TCH_LTO_DRIVERS),$(eval include $(_TCH_DIR)lto.mk))
endif
