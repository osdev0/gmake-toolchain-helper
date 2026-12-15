# Part of gmake-toolchain-helper (see README.md): included by
# TCH_COMPILER_VERSION for each compiler, which _TCH_D names, with what is
# built, the minimum GCC, and the minimum Clang in _TCH_ARG_1 to _TCH_ARG_3.

override _TCH_D_IS := $(_TCH_COMMAND_$(_TCH_D)) is $(call _TCH_KIND_NAME,$(_TCH_KIND_$(_TCH_D)))
override _TCH_D_MIN := $(if $(filter yes,$(_TCH_IS_CLANG_$(_TCH_D))),$(_TCH_ARG_3),$(_TCH_ARG_2))
ifeq ($(_TCH_D_MIN),none)
    override _TCH_D_OTHER := $(if $(filter yes,$(_TCH_IS_CLANG_$(_TCH_D))),GCC,Clang)
    override _TCH_D_OTHER_MIN := $(filter-out none,$(if $(filter yes,$(_TCH_IS_CLANG_$(_TCH_D))),$(_TCH_ARG_2),$(_TCH_ARG_3)))
    $(error $(_TCH_D_IS), $(if $(_TCH_D_OTHER_MIN),but $(_TCH_ARG_1) needs $(_TCH_D_OTHER) $(_TCH_D_OTHER_MIN) or later,which $(_TCH_ARG_1) does not work with))
endif
$(call _TCH_FLOOR,$(_TCH_D_IS) $(_TCH_VERSION_$(_TCH_D)),$(_TCH_KIND_$(_TCH_D)),$(_TCH_VERSION_$(_TCH_D)),$(_TCH_D_MIN),$(_TCH_ARG_1))
