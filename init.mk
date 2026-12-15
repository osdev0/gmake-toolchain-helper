# Part of gmake-toolchain-helper (see README.md): included before the build
# adds its own flags, it records those given and defines the macros. Names
# starting with _TCH_ are private.

# GNU make before 3.81 takes this for an undefined variable.
ifeq ($(or yes),)
    $(error GNU make 3.81 or later is required)
endif

override _TCH_DIR := $(dir $(lastword $(MAKEFILE_LIST)))

# Some checks would pass anything without these.
override _TCH_MISSING := $(shell for u in awk grep head od sed tail; do command -v $$u >/dev/null 2>&1 || echo $$u; done)
ifneq ($(_TCH_MISSING),)
    $(error The toolchain checks need $(_TCH_MISSING), which cannot be found)
endif

# Shell code that starts each check: it undoes options such as -e and
# pipefail, which the checks do not allow for, and makes a temporary directory,
# $$t, which is the tools' TMPDIR too, as some leave files behind when killed
# (GCC 4.8's collect2 does where a check stops reading it). POSIX has no
# mktemp, so mkdir makes it, named after the shell's process, and a number
# that goes up while the name is taken. Some shells only run the EXIT trap at a
# signal that they trap, and the traps come first, as the signal may come while
# the directory is made. Where it cannot be made, $$t is empty and $$tmp_error
# says why.
override _TCH_SH := set +eu; if (set +o pipefail) 2>/dev/null; then set +o pipefail; fi; t=; trap 'rm -rf "$$t"' EXIT; trap 'exit 1' HUP INT TERM; n=0; while :; do d=$${TMPDIR:-/tmp}/tch$$$$.$$n; if tmp_error=$$(mkdir -m 700 "$$d" 2>&1); then t=$$d; TMPDIR=$$t; export TMPDIR; break; fi; test -e "$$d" && test $$n -lt 99 || break; n=$$((n + 1)); done;

# Checks that find no $$t would pass anything, or be left out.
override _TCH_TMP_ERROR := $(shell $(_TCH_SH) test -n "$$t" || printf '%s\n' "$$tmp_error")
ifneq ($(_TCH_TMP_ERROR),)
    $(error The toolchain checks cannot run: $(_TCH_TMP_ERROR))
endif

# Take no settings from the environment.
$(foreach v,TCH_TARGET_MACRO TCH_TARGET_FLAGS TCH_ARCH TCH_FORMAT TCH_CROSS_HINT TCH_CLANG_TARGET TCH_CLANG_LD TCH_LINKER_SCRIPT TCH_TOOLS TCH_MIN_GCC TCH_MIN_CLANG TCH_MIN_DRIVER_GNU_AS TCH_MIN_DRIVER_LD_BFD TCH_MIN_DRIVER_LD_GOLD TCH_MIN_DRIVER_LD_LLD TCH_MIN_LD_BFD TCH_MIN_LD_GOLD TCH_MIN_LD_LLD $(filter TCH_MIN_GNU_% TCH_MIN_LLVM_% TCH_MIN_NASM_%,$(.VARIABLES)) TCH_RECORDS,$(if $(filter environment,$(origin $(v))),$(eval override $(v) :=)))

# Define what the build does not, as make warns of undefined variables.
$(foreach v,TCH_TARGET_MACRO TCH_TARGET_FLAGS TCH_ARCH TCH_FORMAT TCH_CROSS_HINT TCH_CLANG_TARGET TCH_CLANG_LD TCH_LINKER_SCRIPT TCH_TOOLS TCH_MIN_GCC TCH_MIN_CLANG TCH_MIN_DRIVER_GNU_AS TCH_MIN_DRIVER_LD_BFD TCH_MIN_DRIVER_LD_GOLD TCH_MIN_DRIVER_LD_LLD TCH_MIN_LD_BFD TCH_MIN_LD_GOLD TCH_MIN_LD_LLD,$(if $(filter undefined,$(origin $(v))),$(eval $(v) :=)))

ifneq ($(filter undefined environment,$(origin TCH_DRIVERS)),)
    override TCH_DRIVERS := CC
endif
ifeq ($(TCH_DRIVERS),)
    $(error TCH_DRIVERS must name CC, CXX, or both)
endif
ifneq ($(filter-out CC CXX,$(TCH_DRIVERS)),)
    $(error TCH_DRIVERS must name CC, CXX, or both)
endif

# The C++ driver links where there is one.
override _TCH_FLAGS_VAR_CC := CFLAGS
override _TCH_FLAGS_VAR_CXX := CXXFLAGS
override _TCH_LANG_CC := c
override _TCH_LANG_CXX := c++
override _TCH_LINK := $(if $(filter CXX,$(TCH_DRIVERS)),CXX,CC)

# $(call _TCH_FLAGS,driver) is the flags of a driver.
override _TCH_FLAGS = $($(_TCH_FLAGS_VAR_$(1)))
override _TCH_LINK_COMMAND = $($(_TCH_LINK)) $(call _TCH_PROBE_FLAGS,$(call _TCH_FLAGS,$(_TCH_LINK)) $(LDFLAGS))

# Flags given on the command line are expanded recursively: make them simple,
# so that the macros appended to them run once, on the flags as they stood.
$(foreach v,$(foreach d,$(TCH_DRIVERS),$(_TCH_FLAGS_VAR_$(d))) LDFLAGS,$(eval override $(v) := $$($(v))))

# For macro arguments that hold a comma, as make splits them at commas.
override TCH_COMMA := ,
override _TCH_HASH := \#
override _TCH_EMPTY :=
override _TCH_SPACE := $(_TCH_EMPTY) $(_TCH_EMPTY)
override _TCH_TAB := $(_TCH_EMPTY)	$(_TCH_EMPTY)

override _TCH_UPPER = $(shell printf '%s\n' '$(1)' | tr a-z A-Z)

# $(call _TCH_JOIN,names,between,replacement,words) replaces what stands
# between each of the names and its value in the words, which start with a
# space.
override _TCH_JOIN = $(if $(1),$(call _TCH_JOIN,$(wordlist 2,$(words $(1)),$(1)),$(2),$(3),$(subst $(_TCH_SPACE)$(firstword $(1))$(2),$(_TCH_SPACE)$(firstword $(1))$(3),$(4))),$(4))

# Flags that pass the next word on, or take it for a value, and the linker's,
# without dashes, that take a file or another value.
override _TCH_PASS_ON := -Xclang -Xlinker -Xassembler -Xpreprocessor -mllvm
override _TCH_TAKES_VALUE := \
    -MF \
    -MT \
    -MQ \
    -MJ \
    -include \
    -imacros \
    -include-pch \
    -aux-info \
    -T \
    -Ttext \
    -Tdata \
    -Tbss \
    -e \
    -l
override _TCH_LD_FILES := \
    T \
    dT \
    script \
    default-script \
    version-script \
    dynamic-list \
    just-symbols \
    Map \
    dependency-file \
    R \
    library \
    reproduce \
    why-extract \
    print-archive-stats \
    print-symbol-order \
    print-symbol-counts \
    lto-obj-path
override _TCH_LD_VALUES := \
    Ttext \
    Ttext-segment \
    Trodata-segment \
    Tldata-segment \
    Tdata \
    Tbss \
    section-start \
    e \
    entry \
    defsym \
    require-defined \
    orphan-handling \
    soname \
    h \
    plugin \
    rpath \
    rpath-link \
    dynamic-linker \
    I \
    exclude-libs \
    audit \
    depaudit \
    f \
    auxiliary \
    F \
    filter
override _TCH_LD_NAMES = $(foreach f,$(1),-Wl$(TCH_COMMA)-$(f) -Wl$(TCH_COMMA)--$(f))
override _TCH_LD_TAKES_VALUE := $(call _TCH_LD_NAMES,$(_TCH_LD_FILES) $(_TCH_LD_VALUES)) -Wl$(TCH_COMMA)-l

# $(call _TCH_WORDS,flags) makes flags words that can be left out one by one:
# each linker argument gets a "-Wl," of its own, and the flags above are joined
# to the words that follow them. $(call _TCH_UNWORDS,words) undoes that.
override _TCH_WORDS = $(call _TCH_WORDS_LD,$(_TCH_SPACE),$(TCH_COMMA)$(TCH_COMMA),$(call _TCH_WORDS_LD,$(_TCH_SPACE)-Wl$(TCH_COMMA),$(TCH_COMMA),$(call _TCH_WORDS_VALUE,$(call _TCH_WORDS_SPLIT,$(call _TCH_WORDS_PASS_ON,$(strip $(1)))))))
override _TCH_WORDS_PASS_ON = $(call _TCH_JOIN,$(sort $(filter $(_TCH_PASS_ON),$(1))),$(_TCH_SPACE),$(TCH_COMMA),$(_TCH_SPACE)$(1))
override _TCH_WORDS_SPLIT = $(filter-out -Wl,$(foreach f,$(1),$(if $(filter -Wl$(TCH_COMMA)%,$(f)),$(subst $(TCH_COMMA),$(_TCH_SPACE)-Wl$(TCH_COMMA),$(f)),$(if $(findstring $(TCH_COMMA),$(patsubst -Xlinker$(TCH_COMMA)%,%,$(f))),$(f),$(patsubst -Xlinker$(TCH_COMMA)%,-Wl$(TCH_COMMA)%,$(f))))))
override _TCH_WORDS_VALUE = $(strip $(call _TCH_JOIN,$(sort $(filter $(_TCH_TAKES_VALUE),$(1))),$(_TCH_SPACE),,$(_TCH_SPACE)$(1)))
override _TCH_WORDS_LD = $(strip $(call _TCH_JOIN,$(sort $(filter $(_TCH_LD_TAKES_VALUE),$(3))),$(1),$(2),$(_TCH_SPACE)$(3)))
override _TCH_UNWORDS = $(strip $(call _TCH_JOIN,$(_TCH_PASS_ON),$(TCH_COMMA),$(_TCH_SPACE),$(_TCH_SPACE)$(foreach f,$(1),$(if $(filter -Wl$(TCH_COMMA)-%,$(f)),$(subst $(TCH_COMMA)$(TCH_COMMA),$(_TCH_SPACE),$(f)),$(f)))))

# $(call _TCH_WITHOUT,patterns,words,kept) leaves out the words that match the
# patterns but not those kept, and libraries and objects, which may not be
# built yet. Words that may leave a quote open stay, as others are quoted with
# them.
override _TCH_INPUTS = $(filter-out -%,$(filter %.a %.o %.so,$(1))) $(filter-out -Wl$(TCH_COMMA)-%,$(filter -Wl$(TCH_COMMA)%.a -Wl$(TCH_COMMA)%.o -Wl$(TCH_COMMA)%.so,$(1)))
override _TCH_OPENS = $(findstring \,$(1))$(filter %0 %2 %4 %6 %8,$(words $(subst ",x x,x$(1)x)) $(words $(subst ',x x,x$(1)x)))
override _TCH_WITHOUT = $(filter-out $(foreach w,$(filter-out $(3),$(filter $(1),$(2))) $(call _TCH_INPUTS,$(2)),$(if $(call _TCH_OPENS,$(w)),,$(w))),$(2))

# $(call _TCH_PROBE_FLAGS,flags) leaves out what probes cannot take: flags that
# name files, which may not be made yet, or be found only through the build's
# own flags, and flags that have a driver write other files, or print more or
# otherwise. Where the next word names a file that the linker writes, some
# drivers take it for an input, which has to exist, so keep it.
override _TCH_NOT_PROBED := \
    -M% \
    -include% \
    -imacros% \
    -aux-info% \
    -save-temps% \
    --save-temps% \
    -save-stats% \
    --save-stats% \
    -gsplit-dwarf% \
    -fstack-usage \
    -fcallgraph-info% \
    -ftest-coverage \
    --coverage \
    -coverage \
    -fdump-% \
    -fopt-info% \
    -fsave-optimization-record% \
    -foptimization-record-% \
    -ftime-trace% \
    -fdiagnostics-format% \
    -fdiagnostics-add-output% \
    -fdiagnostics-set-output% \
    -v \
    --verbose \
    -T% \
    -l% \
    -Wl$(TCH_COMMA)-l% \
    -Wl$(TCH_COMMA)-v \
    $(addsuffix %,$(call _TCH_LD_NAMES,$(_TCH_LD_FILES) verbose time-trace save-temps))
override _TCH_LD_WRITES := $(addsuffix $(TCH_COMMA)$(TCH_COMMA)%,$(call _TCH_LD_NAMES,Map dependency-file reproduce why-extract print-archive-stats print-symbol-order print-symbol-counts lto-obj-path))
override _TCH_PROBE_FLAGS = $(call _TCH_UNWORDS,$(call _TCH_WITHOUT,$(_TCH_NOT_PROBED),$(call _TCH_WORDS,$(1)),$(_TCH_LD_WRITES)))

# Older makes take a "#" in a call for a comment.
override _TCH_PRINT_COMMANDS := -\#\#\#

# $(call _TCH_LTO,flags) is 1 if the last -flto or -fno-lto is -flto, else 0.
override _TCH_LTO = $(shell $(_TCH_SH) ! printf '%s\n' $(1) | grep -E '^-f(no-)?lto(=|$$)' | tail -n 1 | grep -q '^-flto'; echo $$?)

# $(call _TCH_PLAIN,command) undoes what in the command would keep a flag from
# being found in its diagnostics.
override _TCH_PLAIN = $(if $(filter -fdiagnostics-color -fdiagnostics-color=%,$(1)),-fdiagnostics-color=never) $(if $(filter -fmessage-length=%,$(1)),-fmessage-length=0)

# $(call _TCH_RUN,driver,flags,source,others) runs a driver with flags, and
# others to probe it for, on a source, or the helper's if that is empty.
override _TCH_RUN = LC_ALL=C $($(1)) $(call _TCH_PROBE_FLAGS,$(2)) $(4) $(call _TCH_PLAIN,$($(1)) $(2) $(4)) -x $(_TCH_LANG_$(1)) $(or $(3),'$(_TCH_DIR)source.c')

# $(call _TCH_LINK_NOTHING,command) links nothing.
override _TCH_LINK_NOTHING = LC_ALL=C $(1) $(call _TCH_PLAIN,$(1)) -Wl,--version

# sed options that print what a command of GNU binutils, LLVM, or nasm is, and
# its version (e.g. "GNU 2.42", "LLVM 18.1", or "NASM 2.16"), from the first
# line of its --version, past anything in parentheses, where distributions put
# numbers of their own, but for gold, whose own number follows that of
# binutils. LLVM 7's objcopy and strip print help alone, and nasm before 2.15
# knows only -v.
override _TCH_PROJECT_VERSION := \
    -e '1s/^NASM version \([0-9][0-9.]*\).*/NASM \1/p' \
    -e '1s/^GNU gold [^0-9]*\([0-9][0-9.]*\).*/GNU \1/p' \
    -e ':a' -e 's/([^()]*)//' -e 'ta' \
    -e '1s/^GNU [^ ]* [^0-9]*\([0-9][0-9.]*\).*/GNU \1/p' \
    -e 's/.*LLVM version \([0-9][0-9.]*\).*/LLVM \1/p' \
    -e 's/.*LLD \([0-9][0-9.]*\).*/LLVM \1/p' \
    -e 's/^OVERVIEW: [a-z]* tool$$/LLVM 7/p'

# $(call _TCH_VERSION,driver) is taken without the flags, which the driver may
# be too old for.
override _TCH_VERSION = $(shell $(_TCH_COMMAND_$(1)) -dM -E -x $(_TCH_LANG_$(1)) /dev/null 2>/dev/null | awk '$$2=="$(if $(filter 1,$(TCH_$(1)_IS_CLANG)),__clang_major__,__GNUC__)"{a=$$3} $$2=="$(if $(filter 1,$(TCH_$(1)_IS_CLANG)),__clang_minor__,__GNUC_MINOR__)"{b=$$3} END{if(a!="")print a"."b}')

# $(call _TCH_IS_OLDER,version,other) is 1 if the version is older by its first
# two numbers, and nothing if not, or if either is not known.
override _TCH_IS_OLDER = $(if $(1),$(if $(2),$(shell awk 'BEGIN{split("$(1)",a,".");split("$(2)",b,".");exit !(a[1]+0<b[1]+0||(a[1]+0==b[1]+0&&a[2]+0<b[2]+0))}' && echo 1)))

# A flag's name, up to any "=", with the dashes after the first optional, as
# compilers leave the value out or spell the flag differently.
override _TCH_FLAG_NAME = -$(subst -,-?,$(patsubst -%,%,$(firstword $(subst =, ,$(1)))))

# $(call _TCH_FLAG_IS_NAMED,flag) looks for a diagnostic, in the C locale,
# naming a flag, which has to stand on its own, as "-pie" would otherwise be
# found in a complaint about "-no-pie".
override _TCH_FLAG_IS_NAMED = grep -qE '(error|warning|note):.*[^[:alnum:]]$(call _TCH_FLAG_NAME,$(1))([^-[:alnum:]]|$$)'

# $(call _TCH_OUTPUT,flags) is where a probe with the flags compiles to, a file
# where they write others next to it, which $(call _TCH_MAKE_ROOM,flags) makes
# sure that there is room for.
override _TCH_OUTPUT = $(if $(filter $(_TCH_NOT_PROBED),$(1)),"$$t/out",/dev/null)
override _TCH_MAKE_ROOM = $(_TCH_SH) $(if $(filter $(_TCH_NOT_PROBED),$(1)),test -n "$$t" || { echo "$$tmp_error"; exit; };)

override TCH_DRIVER_HAS_COMPILE_FLAG = $(if $(filter 1,$(shell $(call _TCH_MAKE_ROOM,$(2)) $(call _TCH_RUN,$(1),$(call _TCH_FLAGS,$(1)),,$(2)) -c -o $(call _TCH_OUTPUT,$(2)) 2>&1 >/dev/null | $(call _TCH_FLAG_IS_NAMED,$(2)); echo $$?)),$(if $(call _TCH_BREAKS_COMPILE,$(1),$(2)),,$(2)))

# $(call _TCH_DIFFER,value,other) is nothing where the two are the same.
override _TCH_DIFFER = $(subst x$(1),,x$(2))$(subst x$(2),,x$(1))

# $(call _TCH_BREAKS_COMPILE,driver,flag) is not empty where a driver fails to
# compile with a flag but not without it, whatever its diagnostics call the
# flag, so that a build that fails anyway stops at what fails it first. It
# compiles as the build does, then without LTO, as what is compiled without
# LTO takes the flag too, and what LTO leaves out shows only then, then
# assembles, as the build may assemble with the flags, each by
# $(call _TCH_BREAKS_WITH,driver,flag,flags,source), which may be given flags,
# and a source in place of the helper's. A failure with the flag is compared
# with a compile without it by
# $(call _TCH_BREAKS_IF,error,driver,flags,source).
override _TCH_BREAKS_COMPILE = $(or $(call _TCH_BREAKS_WITH,$(1),$(2),,),$(if $(filter 1,$(call _TCH_LTO,$($(1)) $(call _TCH_FLAGS,$(1)))),$(call _TCH_BREAKS_WITH,$(1),$(2),-fno-lto,)),$(call _TCH_BREAKS_WITH,$(1),$(2),,-x assembler-with-cpp '$(_TCH_DIR)asm.S'))
override _TCH_BREAKS_WITH = $(call _TCH_BREAKS_IF,$(call _TCH_COMPILE_ERROR,$(1),$(call _TCH_FLAGS,$(1)) $(3),$(2),$(4)),$(1),$(3),$(4))
override _TCH_BREAKS_IF = $(if $(1),$(call _TCH_DIFFER,$(1),$(call _TCH_COMPILE_ERROR,$(2),$(call _TCH_FLAGS,$(2)) $(3),,$(4))))

override TCH_COMPILE = $(call TCH_COMPILE_SOURCE,$(1),$(2),)
override TCH_COMPILE_SOURCE = $(call _TCH_RUN,$(1),$(call _TCH_FLAGS,$(1)),$(3),$(2)) -w 2>/dev/null

override TCH_DRIVER_COMPILES_SOURCE = $(filter 1,$(shell $(_TCH_SH) printf '%s\n' '$(subst ','\'',$(2))' | $(call TCH_COMPILE_SOURCE,$(1),-c -o /dev/null,-) && echo 1))

# $(call _TCH_OBJECT_FORMAT,driver) is ELF, Mach-O, PE (for COFF), or unknown,
# by the first bytes of an object that the driver compiles, or nothing where it
# does not. LTO would write bitcode instead.
override _TCH_OBJECT_FORMAT = $(shell $(_TCH_SH) test -n "$$t" || exit; $(call TCH_COMPILE,$(1),-fno-lto -c -o "$$t/out") || exit; case $$(od -A n -t x1 -N 4 "$$t/out" | tr -d ' \n') in (7f454c46) echo ELF ;; (cffaedfe|cefaedfe|feedfacf|feedface) echo Mach-O ;; (4c01*|6486*|64aa*|c401*|0000ffff) echo PE ;; (*) echo unknown ;; esac)

# LTO would write bitcode instead, and od without -v may write "*" for a line
# like the one before.
override TCH_DRIVER_ELF_FLAGS = $(shell $(_TCH_SH) test -n "$$t" || exit; $(call TCH_COMPILE,$(1),-fno-lto -c -o "$$t/out") && od -v -A n -t x1 -N 52 "$$t/out" | awk '{ for (i = 1; i <= NF; i++) b[n++] = $$i } END { if (n < 52 || b[0] != "7f" || b[1] != "45") exit; o = b[4] == "01" ? 36 : 48; if (b[5] == "02") print "0x" b[o] b[o + 1] b[o + 2] b[o + 3]; else print "0x" b[o + 3] b[o + 2] b[o + 1] b[o] }')

override TCH_DRIVER_FIRST_ACCEPTED_COMPILE_FLAG = $(if $(2),$(or $(call TCH_DRIVER_HAS_COMPILE_FLAG,$(1),$(firstword $(2))),$(call TCH_DRIVER_FIRST_ACCEPTED_COMPILE_FLAG,$(1),$(wordlist 2,$(words $(2)),$(2)))))

override TCH_PATH_CHARACTER = $(firstword $(foreach c,$(2),$(if $(findstring $(if $(filter space,$(c)),$(_TCH_SPACE),$(if $(filter tab,$(c)),$(_TCH_TAB),$(c))),$(1)),$(c))))

override TCH_DRIVER_COMPILES_WITH = $(if $(call _TCH_COMPILE_ERROR,$(1),$(call _TCH_FLAGS,$(1)),$(2),),,$(if $(call _TCH_BREAKS_COMPILE,$(1),$(2)),,$(2)))

# Clang is told to warn of the flags that it ignores, as LDFLAGS may say not
# to.
override TCH_DRIVER_HAS_LINK_FLAG = $(if $(filter 1,$(shell $(_TCH_SH) $(call _TCH_LINK_NOTHING,$(_TCH_LINK_COMMAND) $(1) $(if $(filter 1,$(TCH_$(_TCH_LINK)_IS_CLANG)),-Wunused-command-line-argument)) 2>&1 >/dev/null | $(call _TCH_FLAG_IS_NAMED,$(1)); echo $$?)),$(if $(call _TCH_BREAKS_LINK,$(1)),,$(1)))

# $(call _TCH_BREAKS_LINK,flag) is not empty where linking nothing fails with a
# flag but not without it, whatever the diagnostics call the flag, as
# $(call _TCH_LINK_BREAKS_IF,error) compares.
override _TCH_BREAKS_LINK = $(call _TCH_LINK_BREAKS_IF,$(call _TCH_LINK_ERROR,$(call _TCH_FLAGS,$(_TCH_LINK)) $(LDFLAGS),$(1)))
override _TCH_LINK_BREAKS_IF = $(if $(1),$(call _TCH_DIFFER,$(1),$(call _TCH_LINK_ERROR,$(call _TCH_FLAGS,$(_TCH_LINK)) $(LDFLAGS),)))

# Older GNU ld take unknown flags for others (-no-pie for -n -o -pie), so the
# linker's help is searched instead.
override TCH_LINKER_HAS_FLAG = $(if $(filter 1,$(shell $(_TCH_SH) ! LC_ALL=C $(_TCH_LINK_COMMAND) -Wl,--help 2>/dev/null | grep -qE '(^|[[:space:]])-?$(1)([[:space:],=[]|$$)'; echo $$?)),-Wl$(TCH_COMMA)$(1))

# LLD lists no keywords in its help, and newer GNU ld stop at --version before
# warning of unknown ones, so link nothing instead. Any mention of the keyword
# counts, as gold does not call it an error, as does one of -z, which linkers
# of other formats than ELF may not know.
override TCH_LINKER_HAS_Z_FLAG = $(if $(filter 1,$(shell $(_TCH_SH) LC_ALL=C $(_TCH_LINK_COMMAND) -Wl,-z,$(1) -o /dev/null 2>&1 >/dev/null | grep -qE '[^-[:alnum:]](-z|$(1))([^-[:alnum:]]|$$)'; echo $$?)),-Wl$(TCH_COMMA)-z$(TCH_COMMA)$(1))

# Shell code printing why a command whose diagnostics are in "out" failed: the
# first line that is no warning or note, nor says where a diagnostic is, as the
# assembler's heading does, past what collect2 prints for --version.
override _TCH_WHY_FAILED := s=$$?; printf '%s\n' "$$out" | awk '/^collect2 version /{getline;next} NF==0||/(warning|note):|^[ \t]|^In file included from |: ([Ii]n|At) .*:$$|(^|: )Assembler messages:$$/{next} {print;exit}' | grep . || echo "it exited with status $$s"

# $(call _TCH_COMPILE_ERROR,driver,flags,others,source) is why a driver cannot
# compile as _TCH_RUN runs it, and $(call _TCH_LINK_ERROR,flags,others) why
# linking nothing fails, or nothing.
override _TCH_COMPILE_ERROR = $(shell $(call _TCH_MAKE_ROOM,$(3)) out=$$($(call _TCH_RUN,$(1),$(2),$(4),$(3)) -c -o $(call _TCH_OUTPUT,$(3)) 2>&1 >/dev/null) || { $(_TCH_WHY_FAILED); })
override _TCH_LINK_ERROR = $(shell $(_TCH_SH) out=$$($(call _TCH_LINK_NOTHING,$($(_TCH_LINK)) $(call _TCH_PROBE_FLAGS,$(1)) $(2)) 2>&1 >/dev/null) || { $(_TCH_WHY_FAILED); })

# $(call _TCH_DEFINES,driver,macro,flags) is the macro, given as NAME or as
# NAME=VALUE, if the driver defines it with the flags, or else nothing.
override _TCH_DEFINES = $(if $(filter 0,$(shell $(_TCH_SH) $(call _TCH_RUN,$(1),$(3),,) -dM -E 2>/dev/null | $(if $(findstring =,$(2)),grep -qxF '$(_TCH_HASH)define $(subst =, ,$(2))',grep -qE '^.define $(2)( |$$)'); echo $$?)),$(2))

include $(_TCH_DIR)test.mk

# make would expand the macros for the environment.
$(foreach v,$(filter TCH_% _TCH_%,$(.VARIABLES)),$(eval unexport $(v)))

$(foreach _TCH_D,$(TCH_DRIVERS),$(eval include $(_TCH_DIR)target.mk))
