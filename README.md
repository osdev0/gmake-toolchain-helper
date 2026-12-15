# gmake-toolchain-helper

GNU make macros for builds that compile and link freestanding programs with
GCC or Clang, in C, C++, or both, native or cross. They stop the build where
the toolchain is one that it does not work with, or that would build it
wrongly without failing, set Clang up for the target, probe the toolchain for
flags, and rebuild what a change to the toolchain or the flags affects.

They are those of
[autoconf-toolchain-helper](https://github.com/osdev0/autoconf-toolchain-helper),
by the same names, with the same arguments in the same order, but for those
that only configure needs.

## Using it

The build includes `init.mk`, which defines the macros, and calls them in
turn, `TCH_TOOLCHAIN` once its variables hold what the user gives, before it
adds flags of its own, and `TCH_FLAGS` once it has. The macros that check
stop the build, and those that probe expand to the flags that the toolchain
takes, for the build to add. `records.mk` comes once the variables that it
records are final (see Records).

```make
CC := cc
CXX := c++
CFLAGS := -g -O2 -pipe
CXXFLAGS := $(CFLAGS)
LDFLAGS :=
OBJCOPY := objcopy

include gmake-toolchain-helper/init.mk
$(call TCH_TOOLCHAIN,CC,CFLAGS,,LDFLAGS,set CC and CXX to cross compilers,OBJCOPY,ELF,lld,CXX,CXXFLAGS)
$(call TCH_COMPILER_VERSION,the kernel,12,16)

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

$(call TCH_FLAGS,the kernel,x86_64,x86_64-unknown-none-elf,__x86_64__,-m64)
$(call TCH_LINKER,8,2.38,2.38)
override CFLAGS += $(call TCH_DRIVER_HAS_COMPILE_FLAG,CC,-mno-80387)
override CXXFLAGS += $(call TCH_DRIVER_HAS_COMPILE_FLAG,CXX,-mno-80387)
override LDFLAGS += $(call TCH_DRIVER_HAS_LINK_FLAG,-no-pie)
$(call TCH_TEST_LINK,script)

override TCH_RECORDS := $(addprefix obj/,CC CXX CFLAGS CXXFLAGS LDFLAGS)
include gmake-toolchain-helper/records.mk

obj/%.c.o: %.c obj/CC obj/CFLAGS
	$(CC) $(CFLAGS) -c $< -o $@
```

The checks need a working toolchain, so the build includes `init.mk` and calls
the macros only for goals that build something, such as not for `clean`.

`TCH_TOOLCHAIN` makes the flags variables simply expanded. A comma in an
argument is spelt `$(TCH_COMMA)`, as make splits arguments at commas (e.g.
`-Wa$(TCH_COMMA)-misa-spec=2.2`). Names starting with `_TCH_` are private.

## Macros

Those that take a compiler take the variable that holds it, as
`TCH_TOOLCHAIN` names it (e.g. `CC` or `CXX`), and probe it with its flags as
they stand.

- `$(call TCH_TOOLCHAIN,compiler variable,C flags variable,[linker variable],linker flags variable,[wrong target hint],[tool variables],[object format],[Clang linker],[C++ compiler variable],[C++ flags variable])`
  names the variables that hold the toolchain and its flags. Where no linker
  is named, the compiler links, or the C++ compiler, where one is named. The
  hint is what to tell the user where a compiler other than Clang targets
  another architecture. The tools are the variables, whose names start as the
  commands' do, of the nm, objcopy, objdump, readelf, size, and strip that the
  build runs on what the linker links. The format, `ELF`, `PE`, or `Mach-O`,
  is that of the objects that the compilers have to emit. The Clang linker is
  what Clang links with where the flags pick none, as `-fuse-ld` takes it
  (e.g. `lld`), as Clang's own default runs the system's linker, which a cross
  build cannot use. It refuses compilers other than GCC and Clang, and those
  and the LLVM tools older than the oldest that the helper works with (see
  Requirements). A C++ build alone leaves the C compiler and its flags blank.
- `$(call TCH_COMPILER_VERSION,what is built,minimum GCC version,[minimum Clang version])`
  refuses compilers older than a minimum, or refused by a minimum of `none`.
- `$(call TCH_FLAGS,what is built,architecture,[Clang triple],[architecture macro],[architecture flags])`
  gives Clang the triple (e.g. `x86_64-unknown-none-elf`), ahead of its
  flags, and checks that each compiler works with its flags, defines the
  architecture macro, given as its name, with its value where that matters
  (e.g. `__riscv_xlen 64`), unless it is empty, and emits objects of the
  format that `TCH_TOOLCHAIN` names, going by an object that it compiles. The
  architecture is its name for errors, and the architecture flags those of
  the flags that pick it (e.g. `-m32`), with which a compiler that does not
  take the others is checked for its macro. It has Clang link with the linker
  that `TCH_TOOLCHAIN` names unless the flags pick another.
- `$(call TCH_LINKER,[minimum LLD version],[minimum GNU ld version],[minimum gold version])`
  checks that the linker is GNU ld, gold, or LLD, where the build is of ELF,
  and not older than a minimum, the GNU ones by the release of GNU binutils,
  that the compiler runs the linker that `-fuse-ld` asks for, has Clang link
  where it would hand the link over to another compiler driver, and gives LTO
  what Clang leaves out of LTO objects, as Clang gives it to the compiler that
  it runs. It comes before the macros that probe the linker.
- `$(call TCH_MIN_DRIVER_GNU_AS,minimum version)` checks the GNU as that each
  compiler runs.
- `$(call TCH_TEST_LINK,[script],[failed-link retry flags])` links a test
  program, with a part from each compiler, and stops where the linker links it
  wrongly, as some do without failing, where the tools do not take it, or
  where it links only without LTO. With `script`, it also checks that the
  linker follows linker scripts. Where it links wrongly or not at all, each
  compiler is given the first of the retry flags that it takes, or else all
  of them, where the program then links correctly (e.g.
  `-Wa$(TCH_COMMA)-mno-relax -mno-relax`, as some linkers misalign or do not
  link code left to linker relaxation).
  Builds of other formats than ELF are not checked.
- `$(call TCH_TEST_LINK_WITH,compiler,flags variable)` checks the same with
  the flags of a variable in place of the compiler's, for what the build
  compiles with those, and `$(call TCH_TEST_LINK_SCRIPT,compiler,script,sources,pattern)`
  links sources of the build's own, compiled by the compiler as the test
  program is, with its own linker script, the pattern being an extended
  regular expression for what the script's assertions say.
- `$(call TCH_DRIVER_HAS_COMPILE_FLAG,compiler,flag)`,
  `$(call TCH_DRIVER_COMPILES_WITH,compiler,flags)` (for flags that compilers
  do not always name when they reject them),
  `$(call TCH_DRIVER_FIRST_ACCEPTED_COMPILE_FLAG,compiler,flags)` (of
  spellings of the same, e.g. `-mcmodel=medlow -mcmodel=small`),
  `$(call TCH_DRIVER_HAS_LINK_FLAG,flag)`, `$(call TCH_LINKER_HAS_FLAG,flag)`,
  `$(call TCH_LINKER_HAS_Z_FLAG,keyword)`, and
  `$(call TCH_DRIVER_LINKS_WITH,flags)` (for flags that change what is linked)
  expand to the flags that the compiler or the linker takes, in the form that
  the linker flags take them, or with which the test program still links
  correctly, or else to nothing.
- `$(call TCH_PACK_RELATIVE_RELOCS)` expands to the flags that pack relative
  relocations where the linker can, and the test program still links
  correctly.
- `$(call TCH_DRIVER_COMPILES_SOURCE,compiler,source,error)` and
  `$(call TCH_DRIVER_ELF_FLAGS,compiler,pattern,error)` stop with the error
  where the compiler does not compile the source, given as its text, a `#`
  spelt `\#`, or where the flags in the ELF header of an object that it
  compiles, in hexadecimal (e.g. `0x00000041`), do not match a shell pattern,
  for checks of the build's own.
- `$(call TCH_TOOL,variable,what needs it,minimums)` checks a command that the
  build runs against the minimum for what it is, given as words in pairs
  (e.g. `GNU 2.38 LLVM 8`, `NASM 2.12`, or `LD 2.38 GOLD 2.38 LLD 8`), which
  `none` refuses outright.
- `$(call TCH_PATH_CHARACTER,what the path is,path,characters,what to do)`
  stops where a path holds one of the characters, given as words, where
  `space`, `tab`, and `newline` stand for those, a comma is spelt
  `$(TCH_COMMA)`, a `#` `\#`, and a `$` `$$`.
- `$(call TCH_COMPILE,compiler,flags)` expands to a shell command that compiles
  a trivial source with the compiler, its flags, and those given (e.g.
  `-S -o -`), printing no diagnostics, and
  `$(call TCH_COMPILE_SOURCE,compiler,flags,source)` does the same with
  another source (e.g. `-`), for checks of the build's own.

## Results

`TCH_TOOLCHAIN` sets `TCH_<compiler variable>_IS_CLANG` (e.g.
`TCH_CC_IS_CLANG`) to `yes` or `no` for each compiler.

## Records

`records.mk` makes each file in `TCH_RECORDS` a record of the variable that it
is named after (e.g. `obj/CFLAGS` of `CFLAGS`), remade whenever that variable
changes, for the files built with it to depend on. A record of a compiler, or
of a command that `TCH_TOOLCHAIN` or `TCH_TOOL` checks, also holds the first
line of its version, so that one replaced in place counts as changed. It
leaves the default goal as it is, so it can be included ahead of the build's
first rule, and without `init.mk`.

## Requirements

GNU make 3.81 or later, a POSIX shell and utilities, such as `awk`, `grep`,
`od`, and `sed`, and GCC 4.8 or Clang 6 or later, with GNU ld, gold, or LLD 6
or later, and of the LLVM tools that the checks know, those of LLVM 6 or
later.
