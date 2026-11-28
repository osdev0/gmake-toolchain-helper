# gmake-toolchain-helper

GNU make helpers for builds that compile and link a freestanding ELF target
with GCC or Clang, through the C compiler driver, and through the C++ one
for C++ builds. They check that the toolchain works with the flags, say why
it does not where it does not, set Clang up for the target, probe the
toolchain for flags, and rebuild what a change to the toolchain or the
flags affects, so that a build's makefile need only state the flags it
wants.

## Using it

The build includes these files in turn:

1. `init.mk`, once `CC`, `CFLAGS`, and `LDFLAGS`, and for C++ `CXX` and
   `CXXFLAGS`, hold what the user gives, and before the build adds its own
   flags to them. It records the flags as given and defines the macros.
2. `check.mk`, once the build has added its own flags. It checks the
   toolchain and stops the build with an error on any problem it finds.
3. `records.mk`, anywhere once the variables it records are final, even
   before the build's first rule. It makes the records that the build's
   files depend on (see Records).

```make
CC := cc
CXX := c++
CFLAGS := -g -O2 -pipe
CXXFLAGS := $(CFLAGS)
LDFLAGS :=

override TCH_DRIVERS := CC CXX
override TCH_ARCH := x86_64
override TCH_TARGET_MACRO := __x86_64__
override TCH_CLANG_TARGET := x86_64-unknown-none-elf
include gmake-toolchain-helper/init.mk

override CFLAGS += \
    -ffreestanding \
    -mcmodel=kernel
override CXXFLAGS += \
    -ffreestanding \
    -fno-rtti \
    -mcmodel=kernel
override LDFLAGS += \
    -nostdlib \
    -static

include gmake-toolchain-helper/check.mk

override CFLAGS += $(call TCH_DRIVER_HAS_COMPILE_FLAG,CC,-mno-80387)
override CXXFLAGS += $(call TCH_DRIVER_HAS_COMPILE_FLAG,CXX,-mno-80387)
override LDFLAGS += $(call TCH_DRIVER_HAS_LINK_FLAG,-no-pie)

override TCH_RECORDS := $(addprefix obj/,CC CXX CFLAGS CXXFLAGS LDFLAGS)
include gmake-toolchain-helper/records.mk

obj/%.c.o: %.c obj/CC obj/CFLAGS
	$(CC) $(CFLAGS) -c $< -o $@
```

A build includes these only for goals that build something, such as not for
`clean`, as the checks need a working toolchain. Where they are not
included, the macros expand to nothing and the results are empty, so the
lines that use them need no condition of their own.

Names that start with `_TCH_` are private to the helper: a build neither
sets nor uses them.

## Settings

The build knows what it builds for, and tells the helper what it needs to
know of that. None of these settings is required.

This one is set before including `init.mk`:

- `TCH_DRIVERS`: the compiler drivers, `CC`, `CXX`, or both, by default
  `CC`. `CC` is checked as a C compiler with `CFLAGS`, and `CXX` as a C++
  compiler with `CXXFLAGS`. `CXX` links if it is among them, and else
  `CC`, with `LDFLAGS`.

These are set before including `check.mk`:

- `TCH_TARGET_MACRO`: the macro that compilers define for the architecture
  to build for, given as `NAME`, or as `NAME=VALUE` for a value too (e.g.
  `__x86_64__` or `__riscv_xlen=64`), which each driver is checked for.
- `TCH_TARGET_FLAGS`: those of the build's own flags that pick that
  architecture (e.g. `-m32`, with which x86-64 compilers build for ia32).
  Where the build's own flags fail, the macro is checked with the given
  flags and these, or with these alone where the given flags clash with
  them, so that a compiler these make target the architecture is not said
  to target another.
- `TCH_ARCH`: the name of that architecture, which the error gives when a
  driver does not define the macro.
- `TCH_CROSS_HINT`: what that error tells the user, such as how to pick a
  cross compiler.
- `TCH_CLANG_TARGET`: the target triple that each Clang driver is given
  (e.g. `x86_64-unknown-none-elf`). Without it, Clang compiles for its own
  default target.
- `TCH_SELECTORS`: the variables that pick the drivers where they are not
  set themselves (e.g. `TOOLCHAIN TOOLCHAIN_PREFIX`), which the error names
  when a driver cannot be found.

This one is set before including `records.mk`:

- `TCH_RECORDS`: the files to make records in, each named after the
  variable it records (e.g. `$(addprefix obj/,CC CFLAGS LDFLAGS)`).

`init.mk` makes `CFLAGS`, `CXXFLAGS`, and `LDFLAGS` simply expanded, as
those given on the command line are not, so that macros appended to them
with `+=` run once.

## What check.mk does

For each driver:

- It stops if the driver cannot be found, naming what picked it.
- For Clang, it adds `-target` with `TCH_CLANG_TARGET` to the driver, if
  given.
- It checks that the driver compiles with its flags, and if it does not,
  whether the driver itself, the given flags, the architecture it targets,
  by `TCH_TARGET_MACRO` and `TCH_TARGET_FLAGS`, or the build's own flags
  are at fault.
- It checks that the driver emits ELF objects, but for Clang given a
  target, which is taken to be an ELF one.

For the driver that links:

- For Clang, it adds `-fuse-ld=lld` before `LDFLAGS`, so that a `-fuse-ld`
  among them still picks another linker. Where Clang hands the link over to
  another compiler driver, or ignores `-fuse-ld`, it links as for Linux on
  the same architecture, where Clang runs the linker asked for itself.
- It checks that the driver links with its flags and `LDFLAGS`, linking
  nothing, and if it does not, whether the linker cannot be run, or LTO or
  the given `LDFLAGS` are at fault, and that the linker `-fuse-ld` asks for
  is the one that runs.

For each driver whose flags enable LTO, it checks that the linker can take
its LTO objects, which the linker finds out only at the final link, if at
all. GCC's need GCC of the same version to link them, with a linker other
than LLD unless GCC links without its plugin. Clang's need LLD of the same
version or newer, or Clang of the same version or newer linking with LTO.

Afterwards, `TCH_CC_IS_CLANG` and `TCH_CXX_IS_CLANG` are 1 for a driver
that is Clang, and `TCH_CC_LTO` and `TCH_CXX_LTO` are 1 for a driver whose
flags enable LTO, or else 0, for the drivers in `TCH_DRIVERS`.

## Macros

The macros probe the toolchain with the drivers and the flags as they stand
where they are expanded. Those that take a driver take `CC` or `CXX`, and
those that expand to a flag or to nothing can stand as conditions, as in
`ifneq ($(call TCH_LINKER_HAS_FLAG,--pack-dyn-relocs),)`.

- `$(call TCH_DRIVER_HAS_COMPILE_FLAG,driver,flag)` expands to the flag if
  the driver supports it when compiling, or else to nothing. A flag counts
  as supported if no diagnostic names it. A third argument names another
  spelling of the flag that compilers use in their diagnostics (e.g.
  `-mcode-model` for `-mcmodel=medlow`).
- `$(call TCH_DRIVER_COMPILES_WITH,driver,flags)` expands to the flags if
  the driver compiles with them added to its others, or else to nothing,
  for flags that compilers do not always name when they reject them (e.g.
  `-march=rv64imac_zicsr_zifencei`).
- `$(call TCH_DRIVER_HAS_LINK_FLAG,flag)` expands to the flag if the driver
  that links supports it when linking, or else to nothing.
- `$(call TCH_LINKER_HAS_FLAG,flag)` expands to `-Wl,flag` if the linker's
  help lists the flag, or else to nothing.
- `$(call TCH_LINKER_HAS_Z_FLAG,keyword)` expands to `-Wl,-z,keyword` if the
  linker takes the `-z` keyword, or else to nothing.
- `$(call TCH_REQUIRE,value,message)` expands to the value, or stops the
  build with the message if it is empty. The message cannot hold a comma.

## Records

`records.mk` makes each file that `TCH_RECORDS` names a record of the
variable that the file is named after (e.g. `obj/CFLAGS` of `CFLAGS`), and
remakes it whenever the variable's value changes, so that the files built
with the variable, which depend on its record, are built again. It records
each variable as it stands where `records.mk` is included, rather than
with the target specific values of the files that depend on the record,
and leaves the default goal as it was. It needs neither `init.mk` nor
`check.mk`.

## Requirements

GNU make 3.81 or later, a POSIX shell with `awk`, `cmp`, `grep`, `od`, and
`sed`, and GCC or Clang, with GNU ld, gold, or LLD.
