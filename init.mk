# Part of gmake-toolchain-helper (see README.md). Included before the build
# adds its own flags to those given, it records the latter and defines the
# macros. check.mk follows, once the build's own flags are added. Names
# that start with _TCH_ are private to the helper.

override _TCH_DIR := $(dir $(lastword $(MAKEFILE_LIST)))

TCH_DRIVERS ?= CC
ifeq ($(TCH_DRIVERS),)
    $(error TCH_DRIVERS must name CC, CXX, or both)
endif
ifneq ($(filter-out CC CXX,$(TCH_DRIVERS)),)
    $(error TCH_DRIVERS must name CC, CXX, or both)
endif

# The variable holding the flags of each driver, and the language to check
# it in, and the driver that links, which is the C++ one if there is one.
override _TCH_FLAGS_VAR_CC := CFLAGS
override _TCH_FLAGS_VAR_CXX := CXXFLAGS
override _TCH_LANG_CC := c
override _TCH_LANG_CXX := c++
override _TCH_LINK := $(if $(filter CXX,$(TCH_DRIVERS)),CXX,CC)

# The flags of a driver, used as $(call _TCH_FLAGS,driver), and the command
# that links, with the flags it links with.
override _TCH_FLAGS = $($(_TCH_FLAGS_VAR_$(1)))
override _TCH_LINK_COMMAND = $($(_TCH_LINK)) $(call _TCH_FLAGS,$(_TCH_LINK)) $(LDFLAGS)

# The flags as given, to tell their faults from those of the build's own.
$(foreach d,$(TCH_DRIVERS),$(eval override _TCH_GIVEN_FLAGS_$(d) := $$($(_TCH_FLAGS_VAR_$(d)))))
override _TCH_GIVEN_LDFLAGS := $(LDFLAGS)

# Make the flags simply expanded, as those given on the command line are
# not, so that the macros appended to them run once, and see the flags as
# they stood.
$(foreach d,$(TCH_DRIVERS),$(eval override $(_TCH_FLAGS_VAR_$(d)) := $$(_TCH_GIVEN_FLAGS_$(d))))
override LDFLAGS := $(_TCH_GIVEN_LDFLAGS)

override _TCH_COMMA := ,
override _TCH_HASH := \#

# The flag that prints the commands the compiler would run, kept in a
# variable, as older makes take a "#" in a call for a comment.
override _TCH_PRINT_COMMANDS := -\#\#\#

# The name of a flag, up to any "=", with the dashes after the first made
# optional, as compilers leave the value out or spell the flag differently.
override _TCH_FLAG_NAME = -$(subst -,-?,$(patsubst -%,%,$(firstword $(subst =, ,$(1)))))

# Look for a diagnostic naming the flag, or another spelling of it, in the
# untranslated C locale. The name has to stand on its own, as "-pie" would
# otherwise be found inside a complaint about "-no-pie".
override _TCH_FLAG_IS_NAMED = grep -qE '(error|warning|note):.*[^[:alnum:]]($(call _TCH_FLAG_NAME,$(1))$(if $(2),|$(call _TCH_FLAG_NAME,$(2))))([^-[:alnum:]]|$$)'

# Check if a driver supports a flag when compiling, used as
# $(call TCH_DRIVER_HAS_COMPILE_FLAG,driver,flag,spelling), and expanding
# to the flag if it does, or else to nothing. The spelling, which may be
# left out, is another name of the flag that compilers use in diagnostics.
override TCH_DRIVER_HAS_COMPILE_FLAG = $(if $(filter 1,$(shell LC_ALL=C $($(1)) $(call _TCH_FLAGS,$(1)) $(2) -c -x $(_TCH_LANG_$(1)) /dev/null -o /dev/null 2>&1 >/dev/null | $(call _TCH_FLAG_IS_NAMED,$(2),$(3)); echo $$?)),$(2))

# Check if a driver compiles with flags added to its others, used as
# $(call TCH_DRIVER_COMPILES_WITH,driver,flags), and expanding to the flags
# if it does, or else to nothing, for flags that compilers do not always
# name when they reject them.
override TCH_DRIVER_COMPILES_WITH = $(if $(call _TCH_COMPILE_ERROR,$(1),$(call _TCH_FLAGS,$(1)) $(2)),,$(2))

# Check if the driver that links supports a flag when linking, linking
# nothing, used as $(call TCH_DRIVER_HAS_LINK_FLAG,flag), and expanding to
# the flag if it does, or else to nothing.
override TCH_DRIVER_HAS_LINK_FLAG = $(if $(filter 1,$(shell LC_ALL=C $(_TCH_LINK_COMMAND) $(1) -Wl,--version 2>&1 >/dev/null | $(call _TCH_FLAG_IS_NAMED,$(1)); echo $$?)),$(1))

# Check if the linker supports a flag, used as
# $(call TCH_LINKER_HAS_FLAG,flag), and expanding to the flag passed on
# through the driver if it does, or else to nothing. Its help is searched,
# as older GNU ld take unknown flags for different ones (-no-pie for
# -n -o -pie).
override TCH_LINKER_HAS_FLAG = $(if $(filter 1,$(shell ! LC_ALL=C $(_TCH_LINK_COMMAND) -Wl,--help 2>/dev/null | grep -qE '(^|[[:space:]])-?$(1)([[:space:],=[]|$$)'; echo $$?)),-Wl$(_TCH_COMMA)$(1))

# Check if the linker supports a -z keyword, used as
# $(call TCH_LINKER_HAS_Z_FLAG,keyword), and expanding to the keyword passed
# on through the driver if it does, or else to nothing. It links nothing,
# as LLD lists no keywords in its help and newer GNU ld stop at --version
# before warning of unknown ones. Any mention counts, as gold does not call
# it an error.
override TCH_LINKER_HAS_Z_FLAG = $(if $(filter 1,$(shell LC_ALL=C $(_TCH_LINK_COMMAND) -Wl,-z,$(1) -o /dev/null 2>&1 >/dev/null | grep -qE '[^-[:alnum:]]$(1)([^-[:alnum:]]|$$)'; echo $$?)),-Wl$(_TCH_COMMA)-z$(_TCH_COMMA)$(1))

# A value, used as $(call TCH_REQUIRE,value,message), stopping with the
# message instead if it is empty.
override TCH_REQUIRE = $(or $(1),$(error $(2)))

# Shell code printing why a command whose diagnostics are in "out" failed:
# the first line that is not a warning or a note, past the banner and linker
# command line that collect2 prints for --version.
override _TCH_WHY_FAILED := s=$$?; printf '%s\n' "$$out" | awk '/^collect2 version /{getline;next} NF==0||/(warning|note):/{next} {print;exit}' | grep . || echo "it exited with status $$s"

# Why a driver cannot compile with flags, used as
# $(call _TCH_COMPILE_ERROR,driver,flags), or why the driver that links
# cannot link nothing with flags, used as $(call _TCH_LINK_ERROR,flags), or
# else nothing.
override _TCH_COMPILE_ERROR = $(shell out=$$(LC_ALL=C $($(1)) $(2) -c -x $(_TCH_LANG_$(1)) /dev/null -o /dev/null 2>&1 >/dev/null) || { $(_TCH_WHY_FAILED); })
override _TCH_LINK_ERROR = $(shell out=$$(LC_ALL=C $($(_TCH_LINK)) $(1) -Wl,--version 2>&1 >/dev/null) || { $(_TCH_WHY_FAILED); })

# A macro, given as NAME, or as NAME=VALUE for a value too, if a driver
# defines it with flags, used as $(call _TCH_DEFINES,driver,macro,flags),
# or else nothing.
override _TCH_DEFINES = $(if $(filter 0,$(shell $($(1)) $(3) -dM -E -x $(_TCH_LANG_$(1)) /dev/null 2>/dev/null | $(if $(findstring =,$(2)),grep -qxF '$(_TCH_HASH)define $(subst =, ,$(2))',grep -qE '^.define $(2)( |$$)'); echo $$?)),$(2))

# The major version of a driver, Clang's or GCC's, used as
# $(call _TCH_MAJOR,driver) once check.mk has told which it is.
override _TCH_MAJOR = $(shell $($(1)) $(call _TCH_FLAGS,$(1)) -dM -E -x $(_TCH_LANG_$(1)) /dev/null 2>/dev/null | sed -n 's/^.define $(if $(filter 1,$(TCH_$(1)_IS_CLANG)),__clang_major__,__GNUC__) //p')
