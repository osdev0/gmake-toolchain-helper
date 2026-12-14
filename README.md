# gmake-toolchain-helper

GNU make helpers for builds that compile and link programs with GCC or Clang,
in C, C++, or both, hosted or freestanding, native or cross. They stop the
build where the toolchain is not one that it works with, or would build it
wrongly without failing, set Clang up for the target, probe the toolchain for
flags, and rebuild what a change to the toolchain or the flags affects.

## Using it

The build includes these files in turn:

1. `init.mk`, once `CC`, `CFLAGS`, and `LDFLAGS`, and for C++ `CXX` and
   `CXXFLAGS`, hold what the user gives, and before the build adds its own
   flags to them. It defines the macros, and adds the target to Clang's
   drivers.
2. `check.mk`, once the build has added its own flags. It checks the toolchain
   and stops the build with an error where it is one that the build does not
   work with.
3. `link.mk`, if the build wants it, once the flags are final. It links a test
   program with them, and stops the build if the linker does so wrongly, as
   some do without failing, if one of the build's other commands does not take
   what it links, or if the program links only without LTO, where a driver
   uses it. Where the build links with a linker script of its own, it also
   checks that the linker follows one, as `TCH_LINKER_SCRIPT` asks. The test
   program is an ELF one, so builds of other formats are not checked.
4. `records.mk`, once the variables it records are final. It makes the records
   that the build's files depend on (see Records).

```make
CC := cc
CXX := c++
CFLAGS := -g -O2 -pipe
CXXFLAGS := $(CFLAGS)
LDFLAGS :=

override TCH_DRIVERS := CC CXX
override TCH_ARCH := x86_64
override TCH_TARGET_MACRO := __x86_64__
override TCH_FORMAT := ELF
override TCH_CLANG_TARGET := x86_64-unknown-none-elf
override TCH_CLANG_LD := lld
override TCH_LINKER_SCRIPT := 1
include gmake-toolchain-helper/init.mk

override CFLAGS += \
    -ffreestanding \
    -fno-PIC \
    -mcmodel=kernel
override CXXFLAGS += \
    -ffreestanding \
    -fno-PIC \
    -fno-rtti \
    -mcmodel=kernel
override LDFLAGS += \
    -nostdlib \
    -static

include gmake-toolchain-helper/check.mk

override CFLAGS += $(call TCH_DRIVER_HAS_COMPILE_FLAG,CC,-mno-80387)
override CXXFLAGS += $(call TCH_DRIVER_HAS_COMPILE_FLAG,CXX,-mno-80387)
override LDFLAGS += $(call TCH_DRIVER_HAS_LINK_FLAG,-no-pie)

include gmake-toolchain-helper/link.mk

override TCH_RECORDS := $(addprefix obj/,CC CXX CFLAGS CXXFLAGS LDFLAGS)
include gmake-toolchain-helper/records.mk

obj/%.c.o: %.c obj/CC obj/CFLAGS
	$(CC) $(CFLAGS) -c $< -o $@
```

The build includes them only for goals that build something, such as not for
`clean`, as the checks need a working toolchain. The macros and the results
are only defined where they are included, so the lines that use them go under
the same condition.

`init.mk` makes `CFLAGS`, `CXXFLAGS`, and `LDFLAGS` simply expanded. Names that
start with `_TCH_` are private to the helper.

## Settings

None of these is required. They are set with `override`, so that neither the
command line nor the environment changes them.

Before including `init.mk`:

- `TCH_DRIVERS`: the compiler drivers, `CC`, `CXX`, or both, by default `CC`.
  `CC` takes `CFLAGS`, and `CXX` takes `CXXFLAGS`. `CXX` links if it is among
  them, or else `CC`, with `LDFLAGS`.
- `TCH_CLANG_TARGET`: the target triple to give Clang (e.g.
  `x86_64-unknown-none-elf`), by default its own.
- `TCH_CLANG_LD`: the linker for Clang to link with where the user picks none,
  as `-fuse-ld` takes it (e.g. `lld`), which a cross build needs, as Clang's
  own default runs the system's linker. By default, Clang's own.

Before including `check.mk`:

- `TCH_ARCH`: the name of the architecture to build for, which errors give.
- `TCH_TARGET_MACRO`: the macro that compilers for that architecture define,
  as `NAME` or `NAME=VALUE` (e.g. `__x86_64__` or `__riscv_xlen=64`). Drivers
  that are not given a target, as Clang is, are rejected if they do not define
  it.
- `TCH_TARGET_FLAGS`: those of the build's own flags that pick the
  architecture (e.g. `-m32`), with which the macro is looked for if the driver
  does not take all of the flags.
- `TCH_FORMAT`: the name of the object format to build, `ELF`, `PE`, or
  `Mach-O`, which errors give. Every driver is rejected if an object that it
  compiles is of another format.
- `TCH_CROSS_HINT`: what to tell the user when a driver targets another
  architecture, such as how to pick a cross compiler.
- `TCH_TOOLS`: the variables that hold the other commands that the build runs
  (e.g. `OBJCOPY` or `READELF`), those that read what it links being checked to
  take it.
- `TCH_MIN_GCC` and `TCH_MIN_CLANG`: the oldest versions of the drivers that
  the build works with (e.g. `4.8`), or `none` for one that it does not work
  with at all.
- `TCH_MIN_DRIVER_GNU_AS`, `TCH_MIN_DRIVER_LD_BFD`, `TCH_MIN_DRIVER_LD_GOLD`,
  and `TCH_MIN_DRIVER_LD_LLD`: the same for the GNU as, GNU ld, gold, and LLD
  that the drivers run, where they run those, the GNU ones by the release of
  GNU binutils that they come with (e.g. `2.38`), or `none` for one that the
  build does not work with at all.
- `TCH_MIN_LD_BFD`, `TCH_MIN_LD_GOLD`, and `TCH_MIN_LD_LLD`: the same for a
  variable in `TCH_TOOLS` that holds GNU ld, gold, or LLD.
- `TCH_MIN_GNU_`, `TCH_MIN_LLVM_`, and `TCH_MIN_NASM_`, followed by the name of
  a variable in `TCH_TOOLS` (e.g. `TCH_MIN_GNU_OBJCOPY` or `TCH_MIN_NASM_NASM`):
  the same for any other command that it holds, where that is of GNU binutils,
  LLVM, or nasm.

Before including `link.mk`:

- `TCH_LINKER_SCRIPT`: 1 if the build links with a linker script of its own,
  for `link.mk` to check that the linker follows `KEEP` and sets symbols where
  a script does, as some do not.

Before including `records.mk`:

- `TCH_RECORDS`: the files to make records in, each named after the variable
  it records (e.g. `$(addprefix obj/,CC CFLAGS LDFLAGS)`).

## Results

The drivers have to be GCC or Clang. `check.mk` has Clang link with the linker
that `TCH_CLANG_LD` names unless the user picks another, adding what that takes
to `LDFLAGS`. The linker has to be GNU ld, gold, or LLD where it links ELF
objects. Where
Clang leaves the code model that its flags give out of its LTO objects, as
before version 8, or the ABI, that they give or else its default, as some do
for LoongArch and RISC-V, `check.mk` adds what gives it to LTO to `LDFLAGS` as
well, with the extension that the ABI passes floating-point values in.
It refuses LTO with Clang 6 through gold before 2.27 where that code model is
not the small one, as the linker plugin of Clang 6 leaves it out, and such a
gold links what then does not fit wrongly without failing.
Where the linker misaligns or does not link code that is left to linker
relaxation to align, `link.mk` adds to the flags of every driver what keeps it
from relaxing, `-Wa,-mno-relax` if it assembles with that, or else
`-mno-relax`, or both where only both do, if the test program, of which each
driver compiles a part and assembles another, then links correctly.

These are set for each driver in `TCH_DRIVERS`:

- `TCH_CC_IS_CLANG` and `TCH_CXX_IS_CLANG`, by `init.mk`: 1 if the driver is
  Clang, or else 0.
- `TCH_CC_LTO` and `TCH_CXX_LTO`, by `check.mk`: 1 if the driver or its flags
  enable LTO, or else 0.

## Macros

The macros probe the toolchain with the drivers and the flags as they stand
where they are expanded. Those that take a driver take `CC` or `CXX`. Those
that probe the linker go after `check.mk`, which picks Clang's. Those that
expand to a flag expand to nothing if it is not supported, so they can stand
as conditions. A comma in an argument is spelt `$(TCH_COMMA)`, which `init.mk`
sets, as make splits the arguments at commas (e.g.
`-Wa$(TCH_COMMA)-misa-spec=2.2`).

- `$(call TCH_DRIVER_HAS_COMPILE_FLAG,driver,flag)` expands to the flag if the
  driver supports it when compiling, and it does not keep the driver from
  compiling without LTO, where its flags enable LTO, or from assembling.
- `$(call TCH_DRIVER_COMPILES_WITH,driver,flags)` expands to the flags if the
  driver compiles with them, and without LTO and when assembling as above, for
  flags that compilers do not always name when they reject them (e.g.
  `-march=rv64imac_zicsr_zifencei`).
- `$(call TCH_DRIVER_FIRST_ACCEPTED_COMPILE_FLAG,driver,flags)` expands to the
  first of the flags, each a spelling of the same, that the driver supports
  when compiling, as above (e.g. of `-mcmodel=medlow -mcmodel=small`).
- `$(call TCH_DRIVER_HAS_LINK_FLAG,flag)` expands to the flag if the driver
  that links supports it when linking.
- `$(call TCH_LINKER_HAS_FLAG,flag)` expands to `-Wl,flag` if the linker
  supports the flag.
- `$(call TCH_LINKER_HAS_Z_FLAG,keyword)` expands to `-Wl,-z,keyword` if the
  linker supports the keyword.
- `$(call TCH_DRIVER_LINKS_WITH,flags)` expands to the flags if the driver that
  links links a test program correctly with them, and the build's other
  commands take it, for flags that change what is linked (e.g.
  `-Wl,--pack-dyn-relocs=relr`). The test program is an ELF one, so it expands
  to nothing for builds of other formats.
- `$(call TCH_PACK_RELATIVE_RELOCS)` expands to the flags that pack relative
  relocations, as RELR tables take a fraction of the room, where the linker
  can, and the test program then still links correctly and is taken by the
  build's other commands, as older ones do not know RELR, for ELF builds. For a
  program that links a shared library, it expands to nothing where the program
  would then not load, as with LLD before 15, which packs them without the
  version that glibc 2.36 and later require, or where the program requires
  that version of a glibc that does not define it, as GNU ld 2.38 has it do.
- `$(call TCH_DRIVER_COMPILES_SOURCE,driver,source)` expands to 1 if the driver
  compiles the source, given as its text, with its flags, for checks of the
  build's own, such as that `-malign-double` aligns 64-bit types to 8 bytes,
  as Clang before 9 takes it and ignores it. A `#` in it is spelt `\#`.
- `$(call TCH_DRIVER_ELF_FLAGS,driver)` expands to the flags in the ELF header
  of an object that the driver compiles with its flags, without LTO, in
  hexadecimal (e.g. `0x00000041`), for checks of the build's own, such as
  that Clang records the soft float ABI that `-mabi=lp64s` asks for, as Clang
  16 does not.
- `$(call TCH_TEST_LINK_SCRIPT,script,sources,pattern)` compiles sources of the
  build's own with the driver that links and its flags, as the test program
  is, links them with a linker script of the build's own, and expands to what
  goes wrong, as an error to stop the build with, or else to nothing. The
  pattern is an extended regular expression for what the assertions of the
  script say, which tells a link that goes wrong from one that fails.
- `$(call TCH_TEST_LINK_WITH,driver,flags)`, after `link.mk`, checks the test
  program as `link.mk` does with the flags in place of the driver's own, for
  what the build compiles with those, and expands to what goes wrong, as an
  error to stop the build with, or else to nothing, as for builds of other
  formats than ELF.
- `$(call TCH_PATH_CHARACTER,path,characters)` expands to the first of the
  characters that the path holds, for a build to refuse paths that it cannot
  take. The characters are words, a comma spelt `$(TCH_COMMA)`, a `#` `\#`,
  and a `$` `$$`, and `space` and `tab` stand for those.
- `$(call TCH_COMPILE,driver,flags)` expands to a shell command that compiles a
  trivial source with the driver, its flags, and those given (e.g. `-S -o -`),
  printing no diagnostics.
- `$(call TCH_COMPILE_SOURCE,driver,flags,source)` does the same with another
  source (e.g. `-`).

## Records

`records.mk` makes each file in `TCH_RECORDS` a record of the variable that it
is named after (e.g. `obj/CFLAGS` of `CFLAGS`), and remakes it whenever that
variable changes, so that the files that depend on the record are built again.
A record of a driver, or of a command in `TCH_TOOLS`, also holds the first line
of what it prints for its version, so that one replaced in place counts as
changed.
It can be included ahead of the build's first rule, as it leaves the default
goal as it is, and without the other files.

## Requirements

GNU make 3.81 or later, a POSIX shell and utilities, such as `awk`, `grep`,
`od`, and `sed`, with `mktemp`, and GCC or Clang, with GNU ld, gold, or LLD.
