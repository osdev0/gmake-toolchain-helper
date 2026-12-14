# Part of gmake-toolchain-helper (see README.md). Included after init.mk, once
# the build has added its own flags, it has Clang link with the linker asked
# for, and checks the toolchain for what the build does not work with.

ifeq ($(origin _TCH_LINK),undefined)
    $(error init.mk must be included before check.mk)
endif

$(foreach _TCH_D,$(TCH_DRIVERS),$(eval include $(_TCH_DIR)driver.mk))
$(foreach _TCH_T,$(TCH_TOOLS),$(eval include $(_TCH_DIR)tool.mk))

# The flag that picks the linker, which is --ld-path, of Clang's, over any
# -fuse-ld. Have Clang link with the linker that the build names, if there is
# none.
override _TCH_LD_FLAGS := $(filter -fuse-ld=% --ld-path=%,$(_TCH_LINK_COMMAND))
override _TCH_PICKS_LD := $(lastword $(or $(filter --ld-path=%,$(_TCH_LD_FLAGS)),$(_TCH_LD_FLAGS)))
override _TCH_DEFAULT_LD :=
ifeq ($(TCH_$(_TCH_LINK)_IS_CLANG)$(_TCH_PICKS_LD)$(if $(TCH_CLANG_LD),1),11)
    override _TCH_DEFAULT_LD := -fuse-ld=$(TCH_CLANG_LD)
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
# The banner of the linker that runs, from the linker itself, found in the
# commands that the driver prints, as one too old for what the driver passes it
# fails before giving one. GCC's collect2 prints the linker's command after its
# own version, and Clang prints its commands quoted. The banner is taken from
# the link itself if neither is found.
override _TCH_LD_VERSION = $(shell $(_TCH_SH) ld=$$($(call _TCH_LINK_NOTHING,$(_TCH_LINK_COMMAND)) -v 2>&1 </dev/null | sed -n -e '/^collect2 version /{' -e n -e 's/^ *\([^ ]*\).*/\1/p' -e q -e '}' -e 's/^ "\([^"]*\)".*/\1/p' | tail -n 1); { test -n "$$ld" && LC_ALL=C "$$ld" --version </dev/null || $(call _TCH_LINK_NOTHING,$(_TCH_LINK_COMMAND)) </dev/null; } 2>/dev/null | head -n 1)
override _TCH_RUNS_LD_NAMED = $(if $(1),$(shell $(_TCH_SH) ! printf '%s\n' '$(subst ',,$(_TCH_LD_VERSION))' | grep -qiE '(^|[^[:alnum:]])$(1)([^[:alnum:]]|$$)'; echo $$?),1)
# A path can have any name, and ld is LLD on some systems, so look for what it
# prints itself, if it runs, and for the name only if it is not a path.
override _TCH_FUSE_LD_COMMAND := $(filter /% ld,$(patsubst -fuse-ld=%,%,$(_TCH_FUSE_LD)))
override _TCH_FUSE_LD_BANNER := $(if $(_TCH_FUSE_LD_COMMAND),$(shell LC_ALL=C $(_TCH_FUSE_LD_COMMAND) --version 2>/dev/null </dev/null | head -n 1))
override _TCH_RUNS_LD_LIKE = $(if $(subst x$(1),,x$(2))$(subst x$(2),,x$(1)),,1)
override _TCH_RUNS_FUSE_LD = $(if $(if $(_TCH_FUSE_LD_BANNER),$(call _TCH_RUNS_LD_LIKE,$(_TCH_FUSE_LD_BANNER),$(_TCH_LD_VERSION))),1,$(if $(and $(filter /%,$(_TCH_FUSE_LD_COMMAND)),$(_TCH_FUSE_LD_BANNER)),0,$(call _TCH_RUNS_LD_NAMED,$(_TCH_LD_BANNER_NAME))))
unexport _TCH_LD_VERSION _TCH_RUNS_LD_NAMED _TCH_RUNS_LD_LIKE _TCH_RUNS_FUSE_LD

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
    # flag is looked for by compiling, as Clang does not link right yet.
    ifneq ($(_TCH_LINKS_VIA_DRIVER)$(_TCH_RUNS_FUSE_LD),01)
        override LDFLAGS := \
            $(LDFLAGS) \
            -target $(firstword $(subst -, ,$(shell $($(_TCH_LINK)) -dumpmachine 2>/dev/null)))-linux-gnu \
            $(call TCH_DRIVER_HAS_COMPILE_FLAG,$(_TCH_LINK),--no-default-config)

        # Check that this worked, as the linker flags would otherwise reach a
        # compiler driver that knows nothing of them.
        ifeq ($(_TCH_LINKS_VIA_DRIVER),1)
            $(error The compiler $(_TCH_COMMAND_$(_TCH_LINK)) still hands the link over to another compiler driver)
        endif
    endif
endif

# Whether the driver that links emits ELF objects, as the test program of
# link.mk is an ELF one, and the build relies on how GNU ld, gold, and LLD link
# those.
override _TCH_LINKS_ELF := $(if $(filter ELF,$(_TCH_FORMAT_$(_TCH_LINK))),1)

# Check that the linker that runs, if any, is a supported one, going by its
# banner, where it links ELF objects, not too old for the build, or refused by
# a minimum of none, and the one asked for.
override _TCH_LD_BANNER := $(_TCH_LD_VERSION)
override _TCH_LLD_VERSION := $(shell printf '%s\n' '$(subst ',,$(_TCH_LD_BANNER))' | sed -n 's/.*LLD \([0-9][0-9.]*\).*/\1/p')
ifeq ($(_TCH_LINKS_ELF)$(_TCH_LLD_VERSION)$(shell $(_TCH_SH) printf '%s\n' '$(subst ',,$(_TCH_LD_BANNER))' | grep -qE '^(GNU (ld|gold) |$$)'; echo $$?),11)
    $(error The linker is not GNU ld, gold, or LLD, but $(_TCH_LD_BANNER))
endif
ifneq ($(_TCH_LLD_VERSION),)
    ifeq ($(TCH_MIN_DRIVER_LD_LLD),none)
        $(error The linker is LLD $(_TCH_LLD_VERSION), which this build does not work with)
    endif
endif
ifneq ($(call _TCH_IS_OLDER,$(_TCH_LLD_VERSION),$(TCH_MIN_DRIVER_LD_LLD)),)
    $(error The linker is LLD $(_TCH_LLD_VERSION): this build needs LLD $(TCH_MIN_DRIVER_LD_LLD) or later)
endif
override _TCH_GNU_LD_VERSION := $(shell printf '%s\n' '$(subst ',,$(_TCH_LD_BANNER))' | sed -n $(_TCH_PROJECT_VERSION) | sed -n 's/^GNU //p')
override _TCH_GNU_LD_NAME := $(if $(filter gold,$(word 2,$(_TCH_LD_BANNER))),gold of binutils,GNU ld)
override _TCH_GNU_LD_MIN := $(if $(filter gold,$(word 2,$(_TCH_LD_BANNER))),$(TCH_MIN_DRIVER_LD_GOLD),$(TCH_MIN_DRIVER_LD_BFD))
ifneq ($(_TCH_GNU_LD_VERSION),)
    ifeq ($(_TCH_GNU_LD_MIN),none)
        $(error The linker is $(_TCH_GNU_LD_NAME) $(_TCH_GNU_LD_VERSION), which this build does not work with)
    endif
endif
ifneq ($(call _TCH_IS_OLDER,$(_TCH_GNU_LD_VERSION),$(_TCH_GNU_LD_MIN)),)
    $(error The linker is $(_TCH_GNU_LD_NAME) $(_TCH_GNU_LD_VERSION): this build needs $(_TCH_GNU_LD_NAME) $(_TCH_GNU_LD_MIN) or later)
endif
ifneq ($(_TCH_LD_BANNER),)
    ifneq ($(_TCH_FUSE_LD),)
        ifneq ($(_TCH_RUNS_FUSE_LD),1)
            $(error The compiler $(_TCH_COMMAND_$(_TCH_LINK)) ignores $(_TCH_FUSE_LD) and runs another linker: $(_TCH_LD_BANNER))
        endif
    endif
endif

# The drivers whose flags enable LTO, whose LTO objects link.mk links the test
# program with, and whether the driver that links links with LTO.
override _TCH_LTO_DRIVERS := $(strip $(foreach d,$(TCH_DRIVERS),$(if $(filter 1,$(TCH_$(d)_LTO)),$(d))))
override _TCH_LINK_LTO := $(call _TCH_LTO,$(_TCH_LINK_COMMAND))
$(foreach _TCH_D,$(_TCH_LTO_DRIVERS),$(eval include $(_TCH_DIR)lto.mk))
