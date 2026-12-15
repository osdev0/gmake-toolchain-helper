# Part of gmake-toolchain-helper (see README.md): TCH_TOOLCHAIN, with its
# arguments in _TCH_ARG_1 to _TCH_ARG_10.

ifneq ($(_TCH_DRIVERS),)
    $(error TCH_TOOLCHAIN can only come once)
endif

override _TCH_DRIVERS := $(strip $(if $(_TCH_ARG_1),CC) $(if $(_TCH_ARG_9),CXX))
ifeq ($(_TCH_DRIVERS),)
    $(error TCH_TOOLCHAIN names no compiler)
endif
ifeq ($(_TCH_ARG_4),)
    $(error TCH_TOOLCHAIN names no variable for the linker flags)
endif
override _TCH_VAR_CC := $(_TCH_ARG_1)
override _TCH_FLAGS_VAR_CC := $(_TCH_ARG_2)
override _TCH_VAR_CXX := $(_TCH_ARG_9)
override _TCH_FLAGS_VAR_CXX := $(_TCH_ARG_10)
override _TCH_LANG_CC := c
override _TCH_LANG_CXX := c++
override _TCH_LD_VAR := $(_TCH_ARG_3)
override _TCH_LDFLAGS_VAR := $(_TCH_ARG_4)
override _TCH_HINT := $(_TCH_ARG_5)
override _TCH_TOOLS := $(_TCH_ARG_6)
override _TCH_FORMAT := $(_TCH_ARG_7)
override _TCH_CLANG_LD := $(_TCH_ARG_8)
$(foreach d,$(_TCH_DRIVERS),$(eval override _TCH_KEY_$(_TCH_VAR_$(d)) := $(d)))

# The C++ compiler links where there is one, unless the linker is named.
override _TCH_LINK := $(lastword $(_TCH_DRIVERS))
ifneq ($(_TCH_LD_VAR),)
    ifeq ($(strip $($(_TCH_LD_VAR))),)
        $(error $(_TCH_LD_VAR) is empty)
    endif
endif
override _TCH_LD_NAME := $(if $(_TCH_LD_VAR),$($(_TCH_LD_VAR)),the linker)

# Flags given on the command line are expanded recursively: make them simple,
# so that the macros appended to them run once, on the flags as they stood.
$(foreach v,$(foreach d,$(_TCH_DRIVERS),$(_TCH_FLAGS_VAR_$(d))) $(_TCH_LDFLAGS_VAR),$(eval override $(v) := $$($(v))))

$(foreach _TCH_D,$(_TCH_DRIVERS),$(eval include $(_TCH_DIR)compiler.mk))

# The commands that the build runs on what is linked.
override _TCH_T_WHAT :=
override _TCH_T_MINIMUMS :=
$(foreach _TCH_T,$(_TCH_TOOLS),$(eval include $(_TCH_DIR)tool.mk))
