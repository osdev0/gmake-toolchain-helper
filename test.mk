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

# TCH_TEST_LINK_WITH gives flags in place of a driver's.
override _TCH_TEST_DRIVER_FLAGS = $(if $(filter $(1),$(_TCH_INSTEAD_DRIVER)),$(_TCH_INSTEAD_FLAGS),$(call _TCH_FLAGS,$(1)))
override _TCH_INSTEAD_DRIVER :=

# $(call _TCH_TEST_COMPILE,driver,source,prefix) compiles a source of the test
# program, with the flags in the variable that any prefix and the driver name,
# and $(call _TCH_TEST_LINK,flags,script) links it, with link.lds unless a
# script is given, whose assertions of how scripts are followed hold where
# TCH_LINKER_SCRIPT is 1.
override _TCH_TEST_COMPILE = $(call _TCH_RUN,$(1),$(call _TCH_TEST_FLAGS,$(call _TCH_TEST_DRIVER_FLAGS,$(1)) $(if $(3),$($(3)$(1)))),$(if $(filter %.S,$(2)),-x assembler-with-cpp )'$(_TCH_DIR)$(2)',) -w -c $(if $(_TCH_LLD_VERSION),-DTCH_LLD)
override _TCH_TEST_LINK = LC_ALL=C $($(_TCH_LINK)) $(call _TCH_TEST_FLAGS,$(call _TCH_TEST_DRIVER_FLAGS,$(_TCH_LINK)) $(LDFLAGS) $(1)) -nostdlib -w -Xlinker -T -Xlinker '$(or $(2),$(_TCH_DIR)link.lds)'$(if $(2),, -Xlinker --defsym -Xlinker tch_check_script=$(if $(filter 1,$(TCH_LINKER_SCRIPT)),1,0))

# $(call _TCH_TEST_ASSEMBLES,driver,flags) is the flags if the driver assembles
# asm.S with them, or else nothing.
override _TCH_TEST_ASSEMBLES = $(if $(filter 0,$(shell $(_TCH_SH) $(call _TCH_TEST_COMPILE,$(1),asm.S,) -DTCH_PART_$(1) $(2) -o /dev/null >/dev/null 2>&1; echo $$?)),$(2))

# $(call _TCH_TEST_RUN,name,command) stops where the command fails, printing
# the name of what is at fault, and why.
override _TCH_TEST_RUN = out=$$($(2) 2>&1 >/dev/null) || { out=$$($(_TCH_WHY_FAILED)); printf '%s %s\n' $(1) "$$out"; exit; };

# llvm-strip 10 takes no -o, so strip strips a copy in place.
override _TCH_TEST_NM := "$$t/in"
override _TCH_TEST_OBJCOPY := -O binary "$$t/in" "$$t/out"
override _TCH_TEST_OBJDUMP := -d "$$t/in"
override _TCH_TEST_READELF := -a "$$t/in"
override _TCH_TEST_SIZE := "$$t/in"
override _TCH_TEST_STRIP := "$$t/out"
override _TCH_TEST_TOOLS = $(filter NM OBJCOPY OBJDUMP READELF SIZE STRIP,$(TCH_TOOLS))

# link.lds cannot assert under LLD where the functions aligned to 64 bytes end
# up, which LLD 9 misaligns where it does not relax code left to it to align,
# so this reads its map, succeeding if any is misaligned.
override _TCH_TEST_MISALIGNED := $$NF ~ /^tch_(function_[123]|pair_[12]|asm_aligned)$$/ { a = "0" tolower($$1); h = "0123456789abcdef"; if ((index(h, substr(a, length(a) - 1, 1)) - 1) % 4 || index(h, substr(a, length(a), 1)) != 1) bad = 1 } END { exit !bad }

# $(call _TCH_TEST,flags,variables,drivers,prefix) links the test program,
# link.c compiled by the driver that links and part.c and asm.S by each, with
# the flags, and those in the variable that any prefix and the driver name,
# runs the commands of the variables on it, then links it again with part.c
# compiled with LTO by the drivers given, and if that fails, without. It
# expands to TEST, COMPILE, LINK, WRONG (linked wrongly), the variable of a
# command that fails, or LTO (links only without it), and why, or else to
# nothing. The linker script's assertions fail a wrong link but for unknown
# relocations, which some linkers only mention, so any mention counts, as does
# a link that writes nothing, and LLD's map tells where functions end up. The
# rest calls part.c, and no symbol may be left undefined, so that the link
# fails where the linker leaves out what LTO compiles. gold takes an LTO object
# that no plugin of its reads for a linker script, which the reason says.
override _TCH_TEST = $(filter-out PASS,$(or $(shell $(_TCH_SH) \
    test -n "$$t" || { printf 'TEST %s\n' "$$tmp_error"; exit; }; \
    { \
    $(call _TCH_TEST_RUN,COMPILE,$(call _TCH_TEST_COMPILE,$(_TCH_LINK),link.c,$(4)) -fno-lto $(addprefix -DTCH_PART_,$(TCH_DRIVERS)) -o "$$t/link.o") \
    $(foreach d,$(TCH_DRIVERS),$(call _TCH_TEST_RUN,COMPILE,$(call _TCH_TEST_COMPILE,$(d),part.c,$(4)) -fno-lto -DTCH_PART_$(d) -o "$$t/part_$(d).o") $(call _TCH_TEST_RUN,COMPILE,$(call _TCH_TEST_COMPILE,$(d),asm.S,$(4)) -DTCH_PART_$(d) -o "$$t/asm_$(d).o")) \
    out=$$($(call _TCH_TEST_LINK,$(1)) "$$t/link.o" $(foreach d,$(TCH_DRIVERS),"$$t/part_$(d).o" "$$t/asm_$(d).o") $(if $(_TCH_LLD_VERSION),-Xlinker -Map -Xlinker "$$t/map") -o "$$t/in" 2>&1 >/dev/null) || { \
        why=$$($(_TCH_WHY_FAILED)); \
        printf '%s\n' "$$out" | grep -E 'it (ignores KEEP|misaligns functions or data|sets symbols where)' | head -n 1 | sed 's/^/WRONG /' | grep . || printf 'LINK %s\n' "$$why"; \
        exit; }; \
    out=$$(printf '%s\n' "$$out" | grep -E '(^|[[:space:]])relocation' | head -n 1); \
    test -z "$$out" || { printf 'WRONG %s\n' "$$out"; exit; }; \
    test -s "$$t/in" || { echo 'WRONG it writes nothing'; exit; }; \
    $(if $(_TCH_LLD_VERSION),! awk '$(_TCH_TEST_MISALIGNED)' "$$t/map" || { echo 'WRONG it misaligns functions or data'; exit; };) \
    $(foreach v,$(2),out=$$($(if $(filter STRIP,$(v)),cp "$$t/in" "$$t/out" &&) LC_ALL=C $($(v)) $(_TCH_TEST_$(v)) 2>&1 >/dev/null) || { s=$$?; test $$s = 126 || test $$s = 127 || (exit $$s) || { out=$$($(_TCH_WHY_FAILED)); printf '%s %s\n' $(v) "$$out"; exit; }; };) \
    $(if $(3), \
        $(foreach d,$(3),$(call _TCH_TEST_RUN,COMPILE,$(call _TCH_TEST_COMPILE,$(d),part.c,$(4)) -DTCH_PART_$(d) -o "$$t/lto_$(d).o")) \
        out=$$($(call _TCH_TEST_LINK,$(1)) -Wl$(TCH_COMMA)--no-undefined "$$t/link.o" $(foreach d,$(TCH_DRIVERS),"$$t/$(if $(filter $(d),$(3)),lto,part)_$(d).o" "$$t/asm_$(d).o") -o "$$t/out" 2>&1 >/dev/null) || { \
            why=$$($(_TCH_WHY_FAILED)); \
            $(call _TCH_TEST_LINK,$(1)) -Wl$(TCH_COMMA)--no-undefined "$$t/link.o" $(foreach d,$(TCH_DRIVERS),"$$t/part_$(d).o" "$$t/asm_$(d).o") -o "$$t/out" >/dev/null 2>&1 && printf 'LTO %s\n' "$$why" || printf 'LINK %s\n' "$$why"; \
            exit; };) \
    echo PASS; } | sed -e "s|$$t/||g" -e 's/\(lto_[A-Z]*\.o\):[0-9][0-9]*:[0-9][0-9]*: .*/\1: no plugin reads this LTO object$(TCH_COMMA) so it was read as a linker script/'),TEST the shell cannot run the commands))

override TCH_DRIVER_LINKS_WITH = $(if $(1),$(if $(_TCH_LINKS_ELF),$(if $(call _TCH_TEST,$(1),$(_TCH_TEST_TOOLS),,),,$(1))))

# LLD before 15 only knows --pack-dyn-relocs. A program that links a shared
# library has to load too: glibc 2.36 and later refuse RELR tables unless the
# program requires GLIBC_ABI_DT_RELR, which --pack-dyn-relocs leaves out, and
# older ones refuse one that requires it, which GNU ld 2.38 has it do even of a
# glibc that does not define it.
override TCH_PACK_RELATIVE_RELOCS = $(call TCH_DRIVER_LINKS_WITH,$(call _TCH_RELR_LOADS,$(or $(call TCH_LINKER_HAS_Z_FLAG,pack-relative-relocs),$(if $(call TCH_LINKER_HAS_FLAG,--pack-dyn-relocs),-Wl$(TCH_COMMA)--pack-dyn-relocs=relr))))
# $(call _TCH_RELR_LOADS,flags) is the flags where a trivial program linked
# with them links no shared library, requires no GLIBC_ABI_DT_RELR, or links
# only libcs that define it, or else nothing.
override _TCH_RELR_LOADS = $(if $(1),$(if $(shell $(_TCH_SH) out=$$(printf 'int main(void) { return 0; }\n' | $(call _TCH_RUN,$(_TCH_LINK),$(call _TCH_FLAGS,$(_TCH_LINK)) $(LDFLAGS) $(1),-,-Wl$(TCH_COMMA)--trace) -w -o "$$t/out" 2>/dev/null) || { echo 1; exit; }; libs=$$(printf '%s\n' "$$out" | tr -d '()' | grep '\.so[.0-9]*$$'); test -n "$$libs" || { echo 1; exit; }; case '$(1)' in (*pack-dyn-relocs*) exit ;; esac; grep -q GLIBC_ABI_DT_RELR "$$t/out" || { echo 1; exit; }; for l in $$libs; do case $$l in (libc.so.*|*/libc.so.*) grep -q GLIBC_ABI_DT_RELR "$$l" || exit ;; esac; done; echo 1),$(1)))

# $(call _TCH_TEST_MESSAGE,result) is the error for what _TCH_TEST says.
override _TCH_TEST_MESSAGE = $(if $(1),$(call _TCH_TEST_MESSAGE_OF,$(firstword $(1)),$(wordlist 2,$(words $(1)),$(1))))
override _TCH_TEST_MESSAGE_OF = $(if $(filter TEST,$(1)),The toolchain checks cannot run,$(if $(filter COMPILE,$(1)),The compiler $(_TCH_COMMAND_$(or $(_TCH_INSTEAD_DRIVER),$(_TCH_LINK))) cannot compile a test program,$(if $(filter LINK,$(1)),The linker cannot link a test program,$(if $(filter WRONG,$(1)),The linker links a test program wrongly,$(if $(filter LTO,$(1)),LTO does not work with this compiler and linker,The $(1) command $($(1)) does not take what the linker links))))): $(2)

override TCH_TEST_LINK_WITH = $(if $(_TCH_LINKS_ELF),$(call _TCH_TEST_LINK_WITH,$(1),$(2)))
override _TCH_TEST_LINK_WITH = $(eval override _TCH_INSTEAD_DRIVER := $(1))$(eval override _TCH_INSTEAD_FLAGS := $(2))$(call _TCH_TEST_MESSAGE,$(call _TCH_TEST,,$(_TCH_TEST_TOOLS),$(strip $(foreach d,$(TCH_DRIVERS),$(if $(filter 1,$(call _TCH_LTO,$($(d)) $(call _TCH_TEST_DRIVER_FLAGS,$(d)))),$(d)))),))$(eval override _TCH_INSTEAD_DRIVER :=)

override TCH_TEST_LINK_SCRIPT = $(shell $(_TCH_SH) \
    test -n "$$t" || { printf 'The toolchain checks cannot run: %s\n' "$$tmp_error"; exit; }; \
    n=0; objects=; \
    for s in $(2); do \
        n=$$((n + 1)); \
        out=$$(LC_ALL=C $($(_TCH_LINK)) $(call _TCH_TEST_FLAGS,$(call _TCH_FLAGS,$(_TCH_LINK))) -fno-lto -w -c "$$s" -o "$$t/$$n.o" 2>&1 >/dev/null) || { \
            out=$$($(_TCH_WHY_FAILED)); \
            printf 'The compiler %s cannot compile %s: %s\n' '$(subst ','\'',$(_TCH_COMMAND_$(_TCH_LINK)))' "$$s" "$$out"; \
            exit; }; \
        objects="$$objects $$t/$$n.o"; \
    done; \
    out=$$($(call _TCH_TEST_LINK,,$(1)) $$objects -o "$$t/out" 2>&1 >/dev/null) || { \
        why=$$($(_TCH_WHY_FAILED)); \
        printf '%s\n' "$$out" | grep -E '$(3)' | head -n 1 | sed 's/^/The linker links a test program wrongly: /' | grep . || \
            printf 'The linker cannot link a test program: %s\n' "$$why"; \
    })
