# Part of gmake-toolchain-helper (see README.md). Included once the variables
# it records are final, it makes each file that TCH_RECORDS names a record of
# the variable named after it, remade when the variable changes, for the files
# built with the variable to depend on.

# Keep the default goal, which the rules below would otherwise become where
# they come first.
override _TCH_DEFAULT_GOAL := $(.DEFAULT_GOAL)

# Each record gets its variable as set here, as the target specific values of
# the files depending on it would otherwise reach it.
$(foreach f,$(TCH_RECORDS),$(eval $(f): override $(notdir $(f)) := $$($(notdir $(f)))))

define _TCH_NEWLINE


endef

# What a record holds, used as $(call _TCH_RECORD_OF,variable): the value, and,
# for a driver or a command that the checks know, what it says it is, which is
# empty for other variables.
$(foreach f,$(TCH_RECORDS),$(if $(filter override,$(origin _TCH_ID_$(notdir $(f)))),,$(eval override _TCH_ID_$(notdir $(f)) :=)))
override _TCH_RECORD_OF = $($(1))$(if $(_TCH_ID_$(1)), $(_TCH_ID_$(1)))

# A value that a record holds, as it reads back, used as
# $(call _TCH_RECORD,value), and the recipe writing it, used as
# $(call _TCH_WRITE,value,redirection): in pieces, if it is long, as systems
# limit what a command takes.
override _TCH_RECORD = $(if $(word 201,$(1)),$(wordlist 1,200,$(1)) $(call _TCH_RECORD,$(wordlist 201,$(words $(1)),$(1))),$(1))
override _TCH_WRITE = @printf '%s\n' '$(subst ','\'',$(if $(word 201,$(1)),$(wordlist 1,200,$(1)),$(1)))' $(2) $@$(if $(word 201,$(1)),$(_TCH_NEWLINE)$(call _TCH_WRITE,$(wordlist 201,$(words $(1)),$(1)),>>))
override _TCH_DIFFER = $(subst x$(1),,x$(2))$(subst x$(2),,x$(1))
unexport _TCH_NEWLINE _TCH_RECORD_OF _TCH_RECORD _TCH_WRITE _TCH_DIFFER

# Remake the records that differ, compared here rather than by a recipe run
# every time, so that make can still tell when there is nothing to be done.
override _TCH_CHANGED_RECORDS := $(foreach f,$(TCH_RECORDS),$(if $(call _TCH_DIFFER,$(shell cat $(f) 2>/dev/null),$(call _TCH_RECORD,$(call _TCH_RECORD_OF,$(notdir $(f))))),$(f)))
.PHONY: _TCH_FORCE
_TCH_FORCE:
$(_TCH_CHANGED_RECORDS): _TCH_FORCE
$(TCH_RECORDS):
	@mkdir -p "$(dir $@)"
	$(call _TCH_WRITE,$(call _TCH_RECORD_OF,$(notdir $@)),>)

.DEFAULT_GOAL := $(_TCH_DEFAULT_GOAL)
