# Part of gmake-toolchain-helper (see README.md): included by
# TCH_MIN_DRIVER_GNU_AS for each compiler, which _TCH_D names, with its minimum
# in _TCH_AS_MIN, to check the GNU as that the compiler runs with its flags.
# GNU as is asked for its banner on its own, as one too old for what the
# compiler passes fails before giving one. Clang assembles itself unless told
# not to, which its own version covers.

override _TCH_D_AS := $(call _TCH_AS_RUN,$(_TCH_D))
override _TCH_D_AS_IS := $(if $(_TCH_D_AS),$(call _TCH_TOOL_VERSION,'$(subst ','\'',$(_TCH_D_AS))'))
ifeq ($(firstword $(_TCH_D_AS_IS)),GNU)
    $(call _TCH_FLOOR,$(_TCH_COMMAND_$(_TCH_D)) runs GNU as $(word 2,$(_TCH_D_AS_IS)),AS,$(word 2,$(_TCH_D_AS_IS)),$(_TCH_AS_MIN),$(_TCH_NAME))
endif
