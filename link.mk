# Part of gmake-toolchain-helper (see README.md). Included after check.mk,
# once the flags are final, it checks that the linker links correctly, as
# some link wrongly without failing.

ifeq ($(origin _TCH_LLD_VERSION),undefined)
    $(error check.mk must be included before link.mk)
endif

# Flags that the test program is not linked with: the build's linker script,
# as it has its own, those for LTO, as it is linked without, those that need a
# runtime, print more, or write other files, those that make the linker
# stricter, and libraries and objects, which may not be built yet. Those of the
# linker itself are named without a "-Wl,".
override _TCH_TEST_NOT_WITH := \
    -save-temps% \
    --save-temps% \
    -fsanitize% \
    -finstrument-functions% \
    -fstack-protector% \
    -fsplit-stack \
    -fprofile% \
    -ftest-coverage \
    --coverage \
    -pg \
    -fwhole-program \
    -v \
    -T% \
    -l% \
    %.a \
    %.o \
    %.so
override _TCH_TEST_NOT_WITH_LD := \
    -T \
    -script \
    --script \
    -plugin-opt \
    --plugin-opt \
    -Map \
    --Map \
    --dependency-file \
    --orphan-handling \
    --fatal-warnings

# The flags that it is linked with, where each argument for the linker is put
# in a "-Wl," of its own, but along with its value if it is to be left out.
override _TCH_TEST_FLAGS := $(filter-out -Wl,$(foreach f,$(call _TCH_FLAGS,$(_TCH_LINK)) $(LDFLAGS),$(if $(filter -Wl$(_TCH_COMMA)%,$(f)),$(subst $(_TCH_COMMA),$(_TCH_SPACE)-Wl$(_TCH_COMMA),$(f)),$(f))))
override _TCH_TEST_FLAGS := $(subst -Xlinker$(_TCH_SPACE),-Wl$(_TCH_COMMA),$(_TCH_TEST_FLAGS))
override _TCH_TEST_FLAGS := $(subst $(_TCH_SPACE)-T$(_TCH_SPACE),$(_TCH_SPACE)-T,$(_TCH_SPACE)$(_TCH_TEST_FLAGS))
$(foreach f,$(addprefix -Wl$(_TCH_COMMA),$(_TCH_TEST_NOT_WITH_LD)),$(eval override _TCH_TEST_FLAGS := $$(subst $$(f)$$(_TCH_SPACE)-Wl$$(_TCH_COMMA),$$(f)$$(_TCH_COMMA),$$(_TCH_TEST_FLAGS))))
override _TCH_TEST_FLAGS := $(filter-out $(_TCH_TEST_NOT_WITH) $(addsuffix %,$(addprefix -Wl$(_TCH_COMMA),$(_TCH_TEST_NOT_WITH_LD))),$(_TCH_TEST_FLAGS))

# Link the test program. The assertions in its linker script fail the link
# where it goes wrong, but for relocations that the linker does not know,
# which some only mention, so take any mention for a failure.
override _TCH_TEST_COMMAND := \
    LC_ALL=C $($(_TCH_LINK)) \
    $(_TCH_TEST_FLAGS) \
    -nostdlib \
    -fno-lto \
    -w \
    $(if $(_TCH_LLD_VERSION),-DTCH_LLD) \
    -Wl,-T,'$(_TCH_DIR)link.lds' \
    -x $(_TCH_LANG_$(_TCH_LINK)) '$(_TCH_DIR)link.c' \
    -o /dev/null
override _TCH_TEST_ERROR := $(shell out=$$($(_TCH_TEST_COMMAND) 2>&1 >/dev/null) || { $(_TCH_WHY_FAILED); exit; }; printf '%s\n' "$$out" | grep -E '(^|[[:space:]])relocation' | head -n 1)
ifneq ($(_TCH_TEST_ERROR),)
    $(error The linker does not link a test program correctly: $(_TCH_TEST_ERROR))
endif
