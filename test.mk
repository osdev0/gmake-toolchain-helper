# Part of gmake-toolchain-helper (see README.md): included by init.mk, it
# defines the macros that link the test program, of link.c, part.c, and asm.S.

# Besides what probes leave out, the test program is not built with flags that
# need a runtime, a plugin, or the whole program, move functions, name what
# only the build has, or make the linker stricter.
override _TCH_TEST_NOT_WITH := \
    $(_TCH_NOT_PROBED) \
    -fsanitize% \
    -fasan-shadow-offset% \
    -finstrument-functions% \
    -fstack-protector% \
    -fstack-limit% \
    -fsplit-stack \
    -fprofile% \
    -fcoverage% \
    -ftrapv \
    -mfunction-return% \
    -mindirect-branch% \
    -msave-restore \
    -pg \
    -mrecord-mcount \
    -mnop-mcount \
    -fplugin% \
    -fpass-plugin% \
    -fwhole-program% \
    -fvirtual-function-elimination \
    -fpatchable-function-entry% \
    -e% \
    $(addsuffix %,$(call _TCH_LD_NAMES,section-start entry defsym require-defined orphan-handling)) \
    $(call _TCH_LD_NAMES,fatal-warnings) \
    -Wl$(TCH_COMMA)-e$(TCH_COMMA)%

override _TCH_TEST_FLAGS = $(call _TCH_UNWORDS,$(call _TCH_WITHOUT,$(_TCH_TEST_NOT_WITH),$(call _TCH_WORDS,$(1)),))
override _TCH_LD_TEST_FLAGS = $(call _TCH_LD_FROM_WL,$(call _TCH_TEST_FLAGS,$(call _TCH_LD_AS_WL,$(1))))

# TCH_TEST_LINK_WITH gives flags in place of a compiler's, after its target.
override _TCH_TEST_DRIVER_FLAGS = $(if $(filter $(1),$(_TCH_INSTEAD_DRIVER)),$(_TCH_CLANG_$(1)) $(_TCH_INSTEAD_FLAGS),$(call _TCH_FLAGS,$(1)))
override _TCH_INSTEAD_DRIVER :=
override _TCH_INSTEAD_FLAGS :=

# The compilers whose flags enable LTO.
override _TCH_LTO_DRIVERS = $(strip $(foreach d,$(_TCH_DRIVERS),$(if $(filter 1,$(call _TCH_LTO,$(call _TCH_CC,$(d)) $(call _TCH_TEST_DRIVER_FLAGS,$(d)))),$(d))))

# $(call _TCH_TEST_COMPILE,key,source) compiles a source of the test program,
# and $(call _TCH_TEST_LINK,flags,script) links it, with link.lds unless a
# script is given, whose assertions of how scripts are followed hold where
# TCH_TEST_LINK is given "script".
override _TCH_TEST_COMPILE = $(call _TCH_RUN,$(1),$(call _TCH_TEST_FLAGS,$(call _TCH_TEST_DRIVER_FLAGS,$(1))),$(2),) -w -c $(if $(_TCH_LLD_VERSION),-DTCH_LLD)
override _TCH_TEST_LINK = LC_ALL=C $(if $(_TCH_LD_VAR),$($(_TCH_LD_VAR)) $(call _TCH_LD_TEST_FLAGS,$(_TCH_LDFLAGS) $(1)) -T '$(or $(2),$(_TCH_DIR)link.lds)'$(if $(2),, --defsym tch_check_script=$(_TCH_SCRIPT)),$(call _TCH_CC,$(_TCH_LINK)) $(call _TCH_TEST_FLAGS,$(call _TCH_TEST_DRIVER_FLAGS,$(_TCH_LINK)) $(_TCH_LDFLAGS) $(1)) -nostdlib -w -Xlinker -T -Xlinker '$(or $(2),$(_TCH_DIR)link.lds)'$(if $(2),, -Xlinker --defsym -Xlinker tch_check_script=$(_TCH_SCRIPT)))

# $(call _TCH_TEST_ASSEMBLES,key,flags) is the flags if a compiler assembles
# asm.S with them, or else nothing.
override _TCH_TEST_ASSEMBLES = $(if $(filter 0,$(shell $(_TCH_SH) $(call _TCH_TEST_COMPILE,$(1),-x assembler-with-cpp '$(_TCH_DIR)asm.S') -DTCH_PART_$(1) $(2) -o /dev/null >/dev/null 2>&1; echo $$?)),$(2))

# $(call _TCH_TEST_RUN,name,command) stops where the command fails, printing
# the name of what is at fault, and why.
override _TCH_TEST_RUN = out=$$($(2) 2>&1 >/dev/null) || { out=$$($(_TCH_WHY_FAILED)); printf '%s %s\n' $(1) "$$out"; exit; };

# The commands that TCH_TOOLCHAIN names and what they are run with, by the
# start of the name of their variable. llvm-strip 10 takes no -o, so strip
# strips a copy in place.
override _TCH_TEST_TOOLS = $(filter NM% OBJCOPY% OBJDUMP% READELF% SIZE% STRIP%,$(_TCH_TOOLS))
override _TCH_TEST_ARGS = $(if $(filter NM% SIZE%,$(1)),"$$t/in",$(if $(filter OBJCOPY%,$(1)),-O binary "$$t/in" "$$t/out",$(if $(filter OBJDUMP%,$(1)),-d "$$t/in",$(if $(filter READELF%,$(1)),-a "$$t/in","$$t/out"))))

# LLD may assert before relaxing, so where the functions aligned to 64 bytes
# end up, which LLD 9 misaligns where it does not relax code left to it to
# align, is read from its map, succeeding if any is misaligned.
override _TCH_TEST_MISALIGNED := $$NF ~ /^tch_(function_[123]|pair_[12]|asm_aligned)$$/ { a = "0" tolower($$1); h = "0123456789abcdef"; if ((index(h, substr(a, length(a) - 1, 1)) - 1) % 4 || index(h, substr(a, length(a), 1)) != 1) bad = 1 } END { exit !bad }

# $(call _TCH_TEST,flags,variables,keys) links the test program, link.c
# compiled by the compiler that links and part.c and asm.S by each, with the
# linker flags given added, runs the commands of the variables on it, then
# links it again with part.c compiled with LTO by the compilers given, and if
# that fails, without. It expands to TEST, COMPILE_ followed by the compiler,
# LINK, WRONG (linked wrongly), the variable of a command that fails, or LTO
# (links only without it), and why, or else to nothing. The linker script's
# assertions fail a wrong link but for unknown relocations, which some linkers
# only mention, so any mention counts, as does a link that writes nothing, and
# LLD's map tells where functions end up. The rest calls part.c, and no symbol
# may be left undefined, so that the link fails where the linker leaves out
# what LTO compiles. gold takes an LTO object that no plugin of its reads for a
# linker script, which the reason says.
override _TCH_TEST = $(filter-out PASS,$(or $(shell $(_TCH_SH) \
    test -n "$$t" || { printf 'TEST %s\n' "$$tmp_error"; exit; }; \
    { \
    $(call _TCH_TEST_RUN,COMPILE_$(_TCH_LINK),$(call _TCH_TEST_COMPILE,$(_TCH_LINK),'$(_TCH_DIR)link.c') -fno-lto $(addprefix -DTCH_PART_,$(_TCH_DRIVERS)) -o "$$t/link.o") \
    $(foreach d,$(_TCH_DRIVERS),$(call _TCH_TEST_RUN,COMPILE_$(d),$(call _TCH_TEST_COMPILE,$(d),'$(_TCH_DIR)part.c') -fno-lto -DTCH_PART_$(d) -o "$$t/part_$(d).o") $(call _TCH_TEST_RUN,COMPILE_$(d),$(call _TCH_TEST_COMPILE,$(d),-x assembler-with-cpp '$(_TCH_DIR)asm.S') -DTCH_PART_$(d) -o "$$t/asm_$(d).o")) \
    out=$$($(call _TCH_TEST_LINK,$(1),) "$$t/link.o" $(foreach d,$(_TCH_DRIVERS),"$$t/part_$(d).o" "$$t/asm_$(d).o") $(if $(_TCH_LLD_VERSION),$(call _TCH_LD_FLAG,-Map "$$t/map")) -o "$$t/in" 2>&1 >/dev/null) || { \
        why=$$($(_TCH_WHY_FAILED)); \
        printf '%s\n' "$$out" | grep -E 'it (ignores KEEP|misaligns functions or data|sets symbols where)' | head -n 1 | sed 's/^/WRONG /' | grep . || printf 'LINK %s\n' "$$why"; \
        exit; }; \
    out=$$(printf '%s\n' "$$out" | grep -E '(^|[[:space:]])relocation' | head -n 1); \
    test -z "$$out" || { printf 'WRONG %s\n' "$$out"; exit; }; \
    test -s "$$t/in" || { echo 'WRONG it writes nothing'; exit; }; \
    $(if $(_TCH_LLD_VERSION),! awk '$(_TCH_TEST_MISALIGNED)' "$$t/map" || { echo 'WRONG it misaligns functions or data'; exit; };) \
    $(foreach v,$(2),out=$$($(if $(filter STRIP%,$(v)),cp "$$t/in" "$$t/out" &&) LC_ALL=C $($(v)) $(call _TCH_TEST_ARGS,$(v)) 2>&1 >/dev/null) || { s=$$?; test $$s = 126 || test $$s = 127 || (exit $$s) || { out=$$($(_TCH_WHY_FAILED)); printf '%s %s\n' $(v) "$$out"; exit; }; };) \
    $(if $(3), \
        $(foreach d,$(3),$(call _TCH_TEST_RUN,COMPILE_$(d),$(call _TCH_TEST_COMPILE,$(d),'$(_TCH_DIR)part.c') -DTCH_PART_$(d) -o "$$t/lto_$(d).o")) \
        out=$$($(call _TCH_TEST_LINK,$(1),) $(call _TCH_LD_FLAG,--no-undefined) "$$t/link.o" $(foreach d,$(_TCH_DRIVERS),"$$t/$(if $(filter $(d),$(3)),lto,part)_$(d).o" "$$t/asm_$(d).o") -o "$$t/out" 2>&1 >/dev/null) || { \
            why=$$($(_TCH_WHY_FAILED)); \
            $(call _TCH_TEST_LINK,$(1),) $(call _TCH_LD_FLAG,--no-undefined) "$$t/link.o" $(foreach d,$(_TCH_DRIVERS),"$$t/part_$(d).o" "$$t/asm_$(d).o") -o "$$t/out" >/dev/null 2>&1 && printf 'LTO %s\n' "$$why" || printf 'LINK %s\n' "$$why"; \
            exit; };) \
    echo PASS; } | sed -e "s|$$t/||g" -e 's/\(lto_[A-Z]*\.o\):[0-9][0-9]*:[0-9][0-9]*: .*/\1: no plugin reads this LTO object$(TCH_COMMA) so it was read as a linker script/'),TEST the shell cannot run the commands))

# $(call _TCH_TEST_MESSAGE,result) is the error for what _TCH_TEST says, and
# $(call _TCH_STOP,result) stops with it, if any.
override _TCH_TEST_MESSAGE = $(if $(1),$(call _TCH_TEST_MESSAGE_OF,$(firstword $(1)),$(wordlist 2,$(words $(1)),$(1))))
override _TCH_TEST_MESSAGE_OF = $(if $(filter TEST,$(1)),The toolchain checks cannot run,$(if $(filter COMPILE_%,$(1)),$(_TCH_COMMAND_$(patsubst COMPILE_%,%,$(1))) cannot compile a test program for $(_TCH_NAME),$(if $(filter LINK,$(1)),$(_TCH_LD_NAME) cannot link a test program for $(_TCH_NAME),$(if $(filter WRONG,$(1)),$(_TCH_LD_NAME) links a test program wrongly,$(if $(filter LTO,$(1)),LTO does not work with $(_TCH_COMMAND_$(_TCH_LINK)) and $(_TCH_LD_NAME),$($(1)) does not take what $(_TCH_LD_NAME) links))))): $(2)
override _TCH_STOP = $(if $(1),$(error $(call _TCH_TEST_MESSAGE,$(1))))

override TCH_DRIVER_LINKS_WITH = $(if $(1),$(if $(_TCH_LINKS_ELF),$(if $(call _TCH_TEST,$(1),$(_TCH_TEST_TOOLS),),,$(1))))

# LLD before 15 only knows --pack-dyn-relocs.
override TCH_PACK_RELATIVE_RELOCS = $(call TCH_DRIVER_LINKS_WITH,$(or $(call TCH_LINKER_HAS_Z_FLAG,pack-relative-relocs),$(if $(call TCH_LINKER_HAS_FLAG,--pack-dyn-relocs),$(call _TCH_LD_FLAG,--pack-dyn-relocs=relr))))

override TCH_TEST_LINK_WITH = $(if $(_TCH_LINKS_ELF),$(eval override _TCH_INSTEAD_DRIVER := $(call _TCH_KEY,$(1)))$(eval override _TCH_INSTEAD_FLAGS := $$($(2)))$(call _TCH_STOP,$(call _TCH_TEST,,$(_TCH_TEST_TOOLS),$(_TCH_LTO_DRIVERS)))$(eval override _TCH_INSTEAD_DRIVER :=))

# The sources are compiled as the test program is, without LTO, and the
# assertions of the script tell a link that goes wrong from one that fails.
override TCH_TEST_LINK_SCRIPT = $(call _TCH_STOP,$(call _TCH_TEST_SCRIPT,$(call _TCH_KEY,$(1)),$(2),$(3),$(4)))
override _TCH_TEST_SCRIPT = $(shell $(_TCH_SH) \
    test -n "$$t" || { printf 'TEST %s\n' "$$tmp_error"; exit; }; \
    { \
    n=0; set --; \
    for s in $(3); do \
        n=$$((n + 1)); \
        $(call _TCH_TEST_RUN,COMPILE_$(1),$(call _TCH_TEST_COMPILE,$(1),"$$s") -fno-lto -o "$$t/$$n.o") \
        set -- "$$@" "$$t/$$n.o"; \
    done; \
    out=$$($(call _TCH_TEST_LINK,,$(2)) "$$@" -o "$$t/out" 2>&1 >/dev/null) || { \
        why=$$($(_TCH_WHY_FAILED)); \
        printf '%s\n' "$$out" | grep -E '$(4)' | head -n 1 | sed 's/^/WRONG /' | grep . || printf 'LINK %s\n' "$$why"; \
    }; } | sed -e "s|$$t/||g")
