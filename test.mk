# Part of gmake-toolchain-helper (see README.md). Included by init.mk, it
# defines the macros that link the test program, in link.c, part.c, and asm.S.

# Flags that the test program is not built with besides: those that need a
# runtime, a plugin, or the whole program, that move functions, that name what
# only the build has, or that make the linker stricter.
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

# Flags without those, used as $(call _TCH_TEST_FLAGS,flags).
override _TCH_TEST_FLAGS = $(call _TCH_UNWORDS,$(call _TCH_WITHOUT,$(_TCH_TEST_NOT_WITH),$(call _TCH_WORDS,$(1)),))

# The flags of a driver for the test program, or those that TCH_TEST_LINK_WITH
# gives in their place, used as $(call _TCH_TEST_DRIVER_FLAGS,driver).
override _TCH_TEST_DRIVER_FLAGS = $(if $(filter $(1),$(_TCH_INSTEAD_DRIVER)),$(_TCH_INSTEAD_FLAGS),$(call _TCH_FLAGS,$(1)))
override _TCH_INSTEAD_DRIVER :=

# The command compiling a source of the test program with a driver, with the
# flags in the variable that a prefix and the driver name, if there is a
# prefix, added to its others, used as
# $(call _TCH_TEST_COMPILE,driver,source,prefix), and the command linking it
# with flags added to the others, with the test program's linker script, or
# else another, used as $(call _TCH_TEST_LINK,flags,script). Its assertions of
# how linker scripts are followed hold where TCH_LINKER_SCRIPT is 1.
override _TCH_TEST_COMPILE = $(call _TCH_RUN,$(1),$(call _TCH_TEST_FLAGS,$(call _TCH_TEST_DRIVER_FLAGS,$(1)) $(if $(3),$($(3)$(1)))),$(if $(filter %.S,$(2)),-x assembler-with-cpp )'$(_TCH_DIR)$(2)',) -w -c $(if $(_TCH_LLD_VERSION),-DTCH_LLD)
override _TCH_TEST_LINK = LC_ALL=C $($(_TCH_LINK)) $(call _TCH_TEST_FLAGS,$(call _TCH_TEST_DRIVER_FLAGS,$(_TCH_LINK)) $(LDFLAGS) $(1)) -nostdlib -w -Xlinker -T -Xlinker '$(or $(2),$(_TCH_DIR)link.lds)'$(if $(2),, -Xlinker --defsym -Xlinker tch_check_script=$(if $(filter 1,$(TCH_LINKER_SCRIPT)),1,0))

# Check if a driver assembles the part of the test program in asm.S with flags
# added to its others, used as $(call _TCH_TEST_ASSEMBLES,driver,flags), and
# expanding to the flags if so, or else to nothing.
override _TCH_TEST_ASSEMBLES = $(if $(filter 0,$(shell $(_TCH_SH) $(call _TCH_TEST_COMPILE,$(1),asm.S,) -DTCH_PART_$(1) $(2) -o /dev/null >/dev/null 2>&1; echo $$?)),$(2))

# Shell code running a command, and stopping if it fails, having printed a name
# for what is at fault, and why, used as $(call _TCH_TEST_RUN,name,command).
override _TCH_TEST_RUN = out=$$($(2) 2>&1 >/dev/null) || { out=$$($(_TCH_WHY_FAILED)); printf '%s %s\n' $(1) "$$out"; exit; };

# The arguments of those of the build's other commands that read what the
# linker links. strip strips a copy in place, as llvm-strip 10 takes no -o.
override _TCH_TEST_NM := "$$t/in"
override _TCH_TEST_OBJCOPY := -O binary "$$t/in" "$$t/out"
override _TCH_TEST_OBJDUMP := -d "$$t/in"
override _TCH_TEST_READELF := -a "$$t/in"
override _TCH_TEST_SIZE := "$$t/in"
override _TCH_TEST_STRIP := "$$t/out"
override _TCH_TEST_TOOLS = $(filter NM OBJCOPY OBJDUMP READELF SIZE STRIP,$(TCH_TOOLS))

# The awk program reading the map that LLD writes of the test program, where
# its functions that are aligned to 64 bytes end up, which link.lds cannot
# assert under LLD, and succeeding if any is misaligned, as LLD 9 leaves them
# where it does not relax code that the compiler left to it to align.
override _TCH_TEST_MISALIGNED := $$NF ~ /^tch_(function_[123]|pair_[12]|asm_aligned)$$/ { a = "0" tolower($$1); h = "0123456789abcdef"; if ((index(h, substr(a, length(a) - 1, 1)) - 1) % 4 || index(h, substr(a, length(a), 1)) != 1) bad = 1 } END { exit !bad }

# Link the test program, of the part in link.c, which the driver that links
# compiles, and those in part.c and asm.S, which each driver builds, with flags
# added to the others, and with the flags in the variable that a prefix and the
# driver name, if there is a prefix, added to each driver's, then run those of
# the build's other commands that are named on it, then link it again with the
# part in part.c compiled with LTO by the drivers named, and if that fails,
# again without, used as $(call _TCH_TEST,flags,variables,drivers,prefix), and
# expanding to TEST if the test cannot run, COMPILE or LINK if the program
# cannot be compiled or linked, WRONG if it is linked wrongly, the variable of
# a command that fails when it runs, or LTO if it links only without LTO, and
# why, or else to nothing. The assertions in its linker script fail the link
# where it goes wrong, but for relocations that the linker does not know, which
# some only mention, so take any mention for one, as well as a link that writes
# nothing, and for where functions end up under LLD, which its map tells. It is
# compiled without LTO, but linked with the flags for it. The parts in part.c
# are called by the rest, which no undefined symbol may be left in, so that the
# link fails where the linker leaves out what LTO compiles. The reason given
# leaves out the temporary directory, and says so where the linker takes an LTO
# object for a linker script, as gold does with those that no plugin of its
# reads.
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

# Check if the driver that links links the test program correctly with flags
# added to its others, and the build's other commands take it, used as
# $(call TCH_DRIVER_LINKS_WITH,flags), and expanding to the flags if so, or
# else to nothing, as for builds of other formats than ELF, as the test program
# is an ELF one.
override TCH_DRIVER_LINKS_WITH = $(if $(1),$(if $(_TCH_LINKS_ELF),$(if $(call _TCH_TEST,$(1),$(_TCH_TEST_TOOLS),,),,$(1))))

# The flags that pack relative relocations, as RELR tables take a fraction of
# the room, where the linker can, the test program then still links correctly,
# and the build's other commands take it, as older ones do not know RELR, used
# as $(call TCH_PACK_RELATIVE_RELOCS), or else nothing. LLD before 15 only
# knows --pack-dyn-relocs. A program that links a shared library has to load
# too, which _TCH_RELR_LOADS checks: glibc 2.36 and later refuse RELR tables
# but where the program requires GLIBC_ABI_DT_RELR, which --pack-dyn-relocs
# leaves out, and older ones refuse a program that requires it, which GNU ld
# 2.38 has it do even of a glibc that does not define it.
override TCH_PACK_RELATIVE_RELOCS = $(call TCH_DRIVER_LINKS_WITH,$(call _TCH_RELR_LOADS,$(or $(call TCH_LINKER_HAS_Z_FLAG,pack-relative-relocs),$(if $(call TCH_LINKER_HAS_FLAG,--pack-dyn-relocs),-Wl$(TCH_COMMA)--pack-dyn-relocs=relr))))
# Check if a program still loads with flags that pack relative relocations,
# used as $(call _TCH_RELR_LOADS,flags), going by a trivial one linked with the
# build's flags, and expanding to the flags where it links no shared library,
# or where it requires no GLIBC_ABI_DT_RELR, or every libc that it links
# defines that, or else to nothing.
override _TCH_RELR_LOADS = $(if $(1),$(if $(shell $(_TCH_SH) out=$$(printf 'int main(void) { return 0; }\n' | $(call _TCH_RUN,$(_TCH_LINK),$(call _TCH_FLAGS,$(_TCH_LINK)) $(LDFLAGS) $(1),-,-Wl$(TCH_COMMA)--trace) -w -o "$$t/out" 2>/dev/null) || { echo 1; exit; }; libs=$$(printf '%s\n' "$$out" | tr -d '()' | grep '\.so[.0-9]*$$'); test -n "$$libs" || { echo 1; exit; }; case '$(1)' in (*pack-dyn-relocs*) exit ;; esac; grep -q GLIBC_ABI_DT_RELR "$$t/out" || { echo 1; exit; }; for l in $$libs; do case $$l in (libc.so.*|*/libc.so.*) grep -q GLIBC_ABI_DT_RELR "$$l" || exit ;; esac; done; echo 1),$(1)))

# What goes wrong in a test that _TCH_TEST says, as an error to stop the build
# with, used as $(call _TCH_TEST_MESSAGE,result), or else nothing.
override _TCH_TEST_MESSAGE = $(if $(1),$(call _TCH_TEST_MESSAGE_OF,$(firstword $(1)),$(wordlist 2,$(words $(1)),$(1))))
override _TCH_TEST_MESSAGE_OF = $(if $(filter TEST,$(1)),The toolchain checks cannot run,$(if $(filter COMPILE,$(1)),The compiler $(_TCH_COMMAND_$(or $(_TCH_INSTEAD_DRIVER),$(_TCH_LINK))) cannot compile a test program,$(if $(filter LINK,$(1)),The linker cannot link a test program,$(if $(filter WRONG,$(1)),The linker links a test program wrongly,$(if $(filter LTO,$(1)),LTO does not work with this compiler and linker,The $(1) command $($(1)) does not take what the linker links))))): $(2)

# Check that the test program also links correctly, and is taken by the build's
# other commands, with flags in place of those of a driver, for what the build
# compiles with those, used as $(call TCH_TEST_LINK_WITH,driver,flags) after
# link.mk, and expanding to what goes wrong, as an error to stop the build
# with, or else to nothing, as for builds of other formats than ELF.
override TCH_TEST_LINK_WITH = $(if $(_TCH_LINKS_ELF),$(call _TCH_TEST_LINK_WITH,$(1),$(2)))
override _TCH_TEST_LINK_WITH = $(eval override _TCH_INSTEAD_DRIVER := $(1))$(eval override _TCH_INSTEAD_FLAGS := $(2))$(call _TCH_TEST_MESSAGE,$(call _TCH_TEST,,$(_TCH_TEST_TOOLS),$(strip $(foreach d,$(TCH_DRIVERS),$(if $(filter 1,$(call _TCH_LTO,$($(d)) $(call _TCH_TEST_DRIVER_FLAGS,$(d)))),$(d)))),))$(eval override _TCH_INSTEAD_DRIVER :=)

# Compile sources of the build's own, each with the driver that links and its
# flags, as the test program is, and link them with a linker script of the
# build's own, used as $(call TCH_TEST_LINK_SCRIPT,script,sources,pattern),
# where the pattern is an extended regular expression for what the assertions
# of the script say, and expanding to what goes wrong, as an error to stop the
# build with, or else to nothing.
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
