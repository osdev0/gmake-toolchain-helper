# Part of gmake-toolchain-helper (see README.md). Included by check.mk once for
# each variable in TCH_TOOLS, which _TCH_T names, to check the command that it
# holds.

# Check that the command can be found, naming what picked it if not its own
# variable.
ifneq ($(call _TCH_NOT_FOUND,$(_TCH_T)),)
    $(error The $(_TCH_T) command$(if $(strip $($(_TCH_T))), $($(_TCH_T)))$(if $(filter default file,$(origin $(_TCH_T))),$(if $(_TCH_PICKED_BY), (picked by $(_TCH_PICKED_BY)))) was not found$(if $(strip $($(_TCH_T))),,$(_TCH_COMMA) as $(_TCH_T) is empty))
endif

# What it says it is, which records of it hold.
override _TCH_ID_$(_TCH_T) := $(shell { LC_ALL=C $($(_TCH_T)) --version || LC_ALL=C $($(_TCH_T)) --help; } 2>/dev/null </dev/null | head -n 1)

# Check that it is not too old for the build if it is one of GNU binutils or
# LLVM, going by its banner, past anything in parentheses, as distributions put
# numbers of their own there, but for gold, whose own number follows that of
# binutils. LLVM 7's objcopy and strip print help alone.
override _TCH_T_BANNER := $(shell { LC_ALL=C $($(_TCH_T)) --version || LC_ALL=C $($(_TCH_T)) --help; } 2>/dev/null </dev/null | sed -n \
    -e '1s/^GNU gold [^0-9]*\([0-9][0-9.]*\).*/GNU \1/p' \
    -e ':a' -e 's/([^()]*)//' -e 'ta' \
    -e '1s/^GNU [^ ]* [^0-9]*\([0-9][0-9.]*\).*/GNU \1/p' \
    -e 's/.*LLVM version \([0-9][0-9.]*\).*/LLVM \1/p' \
    -e 's/.*LLD \([0-9][0-9.]*\).*/LLVM \1/p' \
    -e 's/^OVERVIEW: [a-z]* tool$$/LLVM 7/p' | head -n 1)
override _TCH_T_MIN := $(value TCH_MIN_$(firstword $(_TCH_T_BANNER))_$(_TCH_T))
ifneq ($(call _TCH_IS_OLDER,$(word 2,$(_TCH_T_BANNER)),$(_TCH_T_MIN)),)
    override _TCH_T_NAME := $(patsubst GNU,GNU binutils,$(firstword $(_TCH_T_BANNER)))
    $(error The $(_TCH_T) command $($(_TCH_T)) is of $(_TCH_T_NAME) $(word 2,$(_TCH_T_BANNER)): this build needs $(_TCH_T_NAME) $(_TCH_T_MIN) or later)
endif
