# Part of gmake-toolchain-helper (see README.md). Included by init.mk, it
# defines the macros that link the test program, in link.c.

# Flags that the test program is not built with: those that need a runtime or
# the whole program, that move functions, or that name what only the build has,
# such as its linker script, and libraries and objects, which may not be built
# yet. Then those of the linker, which take a value, without the dashes, and
# those that do not, which make it stricter.
override _TCH_TEST_NOT_WITH := \
    -fsanitize% \
    -finstrument-functions% \
    -fstack-protector% \
    -fstack-limit% \
    -fsplit-stack \
    -fprofile% \
    -ftrapv \
    -mfunction-return% \
    -mindirect-branch% \
    -msave-restore \
    -pg \
    -fwhole-program% \
    -fvirtual-function-elimination \
    -fpatchable-function-entry% \
    -T% \
    -e% \
    -l% \
    %.a \
    %.o \
    %.so
override _TCH_TEST_NOT_WITH_LD := \
    T \
    Ttext \
    Ttext-segment \
    Trodata-segment \
    Tldata-segment \
    Tdata \
    Tbss \
    script \
    section-start \
    entry \
    defsym \
    require-defined \
    Map \
    dependency-file \
    orphan-handling
override _TCH_TEST_NOT_WITH_LD := $(foreach f,$(_TCH_TEST_NOT_WITH_LD),-Wl$(_TCH_COMMA)-$(f) -Wl$(_TCH_COMMA)--$(f))
override _TCH_TEST_NOT_WITH += \
    $(addsuffix %,$(_TCH_TEST_NOT_WITH_LD)) \
    -Wl$(_TCH_COMMA)-e$(_TCH_COMMA)% \
    -Wl$(_TCH_COMMA)-fatal-warnings \
    -Wl$(_TCH_COMMA)--fatal-warnings

# Flags with each argument for the linker in a "-Wl," of its own, used as
# $(call _TCH_TEST_SPLIT,flags).
override _TCH_TEST_SPLIT = $(subst -Xlinker$(_TCH_SPACE),-Wl$(_TCH_COMMA),$(filter-out -Wl,$(foreach f,$(1),$(if $(filter -Wl$(_TCH_COMMA)%,$(f)),$(subst $(_TCH_COMMA),$(_TCH_SPACE)-Wl$(_TCH_COMMA),$(f)),$(f)))))

# Flags without those, and their values, used as $(call _TCH_TEST_FLAGS,flags).
override _TCH_TEST_FLAGS = $(filter-out $(_TCH_TEST_NOT_WITH),$(call _TCH_JOIN,$(_TCH_TEST_NOT_WITH_LD) -Wl$(_TCH_COMMA)-e,$(_TCH_SPACE)-Wl$(_TCH_COMMA),$(_TCH_COMMA),$(call _TCH_JOIN,-T -Ttext -Tdata -Tbss -e -l,$(_TCH_SPACE),,$(_TCH_SPACE)$(call _TCH_TEST_SPLIT,$(call _TCH_PROBE_FLAGS,$(1))))))

# The command compiling a source of the test program with a driver, used as
# $(call _TCH_TEST_COMPILE,driver,source), and the command linking it with
# flags added to the others, used as $(call _TCH_TEST_LINK,flags).
override _TCH_TEST_COMPILE = $(call _TCH_RUN,$(1),$(call _TCH_TEST_FLAGS,$(call _TCH_FLAGS,$(1))),'$(_TCH_DIR)$(2)') -w -c $(if $(_TCH_LLD_VERSION),-DTCH_LLD)
override _TCH_TEST_LINK = LC_ALL=C $($(_TCH_LINK)) $(call _TCH_TEST_FLAGS,$(call _TCH_FLAGS,$(_TCH_LINK)) $(LDFLAGS) $(1)) -nostdlib -w -Xlinker -T -Xlinker '$(_TCH_DIR)link.lds'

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
# $(call _TCH_TEST,flags,variables), and expanding to MKTEMP, LINK, or the
# command's variable, and why, if one fails, or else to nothing. The assertions
# in its linker script fail the link where it goes wrong, but for relocations
# that the linker does not know, which some only mention, so take any mention
# for a failure. It is compiled without LTO, but linked with the flags for it.
# Some shells clean up at a signal only if they trap it.
override _TCH_TEST = $(filter-out PASS,$(or $(shell \
    t=$$(mktemp -d 2>&1) || { printf 'MKTEMP %s\n' "$$t"; exit; }; \
    trap 'rm -rf "$$t"' EXIT; \
    trap 'exit 1' HUP INT TERM; \
    $(call _TCH_TEST_RUN,LINK,$(call _TCH_TEST_COMPILE,$(_TCH_LINK),link.c) -fno-lto -o "$$t/link.o") \
    $(call _TCH_TEST_RUN,LINK,$(call _TCH_TEST_LINK,$(1)) "$$t/link.o" -o "$$t/in") \
    out=$$(printf '%s\n' "$$out" | grep -E '(^|[[:space:]])relocation' | head -n 1); \
    test -z "$$out" || { printf 'LINK %s\n' "$$out"; exit; }; \
    $(foreach v,$(value 2),$(call _TCH_TEST_RUN,$(v),LC_ALL=C $($(v)) $(_TCH_TEST_$(v)))) \
    echo PASS),LINK the shell cannot run the commands))

# Check if the driver that links links the test program correctly with flags
# added to its others, and the build's other commands take it, used as
# $(call TCH_DRIVER_LINKS_WITH,flags), and expanding to the flags if so, or
# else to nothing.
override TCH_DRIVER_LINKS_WITH = $(if $(1),$(if $(call _TCH_TEST,$(1),$(_TCH_TEST_TOOLS)),,$(1)))
