# Part of gmake-toolchain-helper (see README.md): included once the variables
# that it records are final, it makes each file in TCH_RECORDS a record of the
# variable that it is named after, remade when the variable changes.

# Take no records from the environment.
ifneq ($(filter undefined environment,$(origin TCH_RECORDS)),)
    override TCH_RECORDS :=
endif

# The rules below would otherwise become the default goal where they come
# first.
override _TCH_DEFAULT_GOAL := $(.DEFAULT_GOAL)

# The target-specific values of the files that depend on a record would
# otherwise reach it.
$(foreach f,$(TCH_RECORDS),$(eval $(f): override $(notdir $(f)) := $$($(notdir $(f)))))

define _TCH_NEWLINE


endef

# $(call _TCH_RECORD_OF,variable) is the value, with what a driver or a
# command that the checks know says it is.
$(foreach f,$(TCH_RECORDS),$(if $(filter override,$(origin _TCH_ID_$(notdir $(f)))),,$(eval override _TCH_ID_$(notdir $(f)) :=)))
override _TCH_RECORD_OF = $($(1))$(if $(_TCH_ID_$(1)), $(_TCH_ID_$(1)))

# $(call _TCH_RECORD,value) is the value as it reads back, and
# $(call _TCH_WRITE,value,redirection) writes it, in pieces if it is long, as
# systems limit what a command takes.
override _TCH_RECORD = $(if $(word 201,$(1)),$(wordlist 1,200,$(1)) $(call _TCH_RECORD,$(wordlist 201,$(words $(1)),$(1))),$(1))
override _TCH_WRITE = @printf '%s\n' '$(subst ','\'',$(if $(word 201,$(1)),$(wordlist 1,200,$(1)),$(1)))' $(2) $@$(if $(word 201,$(1)),$(_TCH_NEWLINE)$(call _TCH_WRITE,$(wordlist 201,$(words $(1)),$(1)),>>))
override _TCH_DIFFER = $(subst x$(1),,x$(2))$(subst x$(2),,x$(1))
unexport _TCH_NEWLINE _TCH_RECORD_OF _TCH_RECORD _TCH_WRITE _TCH_DIFFER

# Compared here rather than by a recipe run every time, so that make can still
# tell when there is nothing to be done.
override _TCH_CHANGED_RECORDS := $(foreach f,$(TCH_RECORDS),$(if $(call _TCH_DIFFER,$(shell cat $(f) 2>/dev/null),$(call _TCH_RECORD,$(call _TCH_RECORD_OF,$(notdir $(f))))),$(f)))
.PHONY: _TCH_FORCE
_TCH_FORCE:
$(_TCH_CHANGED_RECORDS): _TCH_FORCE
$(TCH_RECORDS):
	@mkdir -p "$(dir $@)"
	$(call _TCH_WRITE,$(call _TCH_RECORD_OF,$(notdir $@)),>)

.DEFAULT_GOAL := $(_TCH_DEFAULT_GOAL)
