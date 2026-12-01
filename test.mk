# Part of gmake-toolchain-helper (see README.md). Included by init.mk, it
# defines the macros that link the test program, in link.c.

# Flags that the test program is not built with: the build's linker script, as
# it has its own, those that need a runtime or the whole program, print more,
# or write other files, those that make the linker stricter, and libraries and
# objects, which may not be built yet. Those of the linker itself are named
# without a "-Wl,".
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
    -Map \
    --Map \
    --dependency-file \
    --orphan-handling \
    --fatal-warnings

# Flags with each argument for the linker in a "-Wl," of its own, used as
# $(call _TCH_TEST_SPLIT,flags).
override _TCH_TEST_SPLIT = $(subst $(_TCH_SPACE)-T$(_TCH_SPACE),$(_TCH_SPACE)-T,$(_TCH_SPACE)$(subst -Xlinker$(_TCH_SPACE),-Wl$(_TCH_COMMA),$(filter-out -Wl,$(foreach f,$(1),$(if $(filter -Wl$(_TCH_COMMA)%,$(f)),$(subst $(_TCH_COMMA),$(_TCH_SPACE)-Wl$(_TCH_COMMA),$(f)),$(f))))))

# Split flags with each of those named joined to its value, used as
# $(call _TCH_TEST_JOIN,names,flags).
override _TCH_TEST_JOIN = $(if $(1),$(call _TCH_TEST_JOIN,$(wordlist 2,$(words $(1)),$(1)),$(subst $(firstword $(1))$(_TCH_SPACE)-Wl$(_TCH_COMMA),$(firstword $(1))$(_TCH_COMMA),$(2))),$(2))

# The flags that the test program is linked with, with others added to them,
# used as $(call _TCH_TEST_FLAGS,flags).
override _TCH_TEST_FLAGS = $(filter-out $(_TCH_TEST_NOT_WITH) $(addsuffix %,$(addprefix -Wl$(_TCH_COMMA),$(_TCH_TEST_NOT_WITH_LD))),$(call _TCH_TEST_JOIN,$(addprefix -Wl$(_TCH_COMMA),$(_TCH_TEST_NOT_WITH_LD)),$(call _TCH_TEST_SPLIT,$(call _TCH_FLAGS,$(_TCH_LINK)) $(LDFLAGS) $(1))))

# The command compiling a source of the test program with a driver, used as
# $(call _TCH_TEST_COMPILE,driver,source), and the command linking it with
# flags added to the others, used as $(call _TCH_TEST_LINK,flags).
override _TCH_TEST_COMPILE = $(call _TCH_RUN,$(1),$(filter-out $(_TCH_TEST_NOT_WITH),$(call _TCH_FLAGS,$(1))),'$(_TCH_DIR)$(2)') -w -c $(if $(_TCH_LLD_VERSION),-DTCH_LLD)
override _TCH_TEST_LINK = LC_ALL=C $($(_TCH_LINK)) $(call _TCH_TEST_FLAGS,$(1)) -nostdlib -w -Wl,-T,'$(_TCH_DIR)link.lds'

# Shell code running a command, and stopping if it fails, having printed a name
# for what is at fault, and why, used as $(call _TCH_TEST_RUN,name,command).
override _TCH_TEST_RUN = out=$$($(2) 2>&1 >/dev/null) || { out=$$($(_TCH_WHY_FAILED)); printf '%s %s\n' $(1) "$$out"; exit; };

# The arguments of those of the build's other commands that read what the
# linker links.
override _TCH_TEST_NM := "$$t/in"
override _TCH_TEST_OBJCOPY := -O binary "$$t/in" "$$t/out"
override _TCH_TEST_OBJDUMP := -d "$$t/in"
override _TCH_TEST_READELF := -a "$$t/in"
override _TCH_TEST_SIZE := "$$t/in"
override _TCH_TEST_STRIP := -o "$$t/out" "$$t/in"
override _TCH_TEST_TOOLS = $(filter NM OBJCOPY OBJDUMP READELF SIZE STRIP,$(TCH_TOOLS))

# Link the test program with flags added to the others, then run those of the
# build's other commands that are named on it, used as
# $(call _TCH_TEST,flags,variables), and expanding to LINK, or the command's
# variable, and why, if one fails, or else to nothing. The assertions in its
# linker script fail the link where it goes wrong, but for relocations that the
# linker does not know, which some only mention, so take any mention for a
# failure. It is compiled without LTO, but linked with the flags for it.
override _TCH_TEST = $(shell \
    t=$$(mktemp -d 2>&1) || { printf 'LINK %s\n' "$$t"; exit; }; \
    trap 'rm -rf "$$t"' EXIT; \
    $(call _TCH_TEST_RUN,LINK,$(call _TCH_TEST_COMPILE,$(_TCH_LINK),link.c) -fno-lto -o "$$t/link.o") \
    $(call _TCH_TEST_RUN,LINK,$(call _TCH_TEST_LINK,$(1)) "$$t/link.o" -o "$$t/in") \
    out=$$(printf '%s\n' "$$out" | grep -E '(^|[[:space:]])relocation' | head -n 1); \
    test -z "$$out" || { printf 'LINK %s\n' "$$out"; exit; }; \
    $(foreach v,$(value 2),$(call _TCH_TEST_RUN,$(v),LC_ALL=C $($(v)) $(_TCH_TEST_$(v)))))

# Check if the driver that links links the test program correctly with flags
# added to its others, and the build's other commands take it, used as
# $(call TCH_DRIVER_LINKS_WITH,flags), and expanding to the flags if so, or
# else to nothing.
override TCH_DRIVER_LINKS_WITH = $(if $(1),$(if $(call _TCH_TEST,$(1),$(_TCH_TEST_TOOLS)),,$(1)))
