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

# Remake the records that differ, compared here rather than by a recipe run
# every time, so that make can still tell when there is nothing to be done.
override _TCH_CHANGED_RECORDS := $(foreach f,$(TCH_RECORDS),$(shell printf '%s\n' '$(subst ','\'',$($(notdir $(f))))' | cmp -s - $(f) 2>/dev/null || echo $(f)))
.PHONY: _TCH_FORCE
_TCH_FORCE:
$(_TCH_CHANGED_RECORDS): _TCH_FORCE
$(TCH_RECORDS):
	@mkdir -p "$(dir $@)"
	@printf '%s\n' '$(subst ','\'',$($(notdir $@)))' > $@

.DEFAULT_GOAL := $(_TCH_DEFAULT_GOAL)
