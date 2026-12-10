SHELL := /bin/bash
TERRAFORM ?= terraform

.PHONY: init fmt validate test docs

init:
	$(TERRAFORM) init

fmt:
	$(TERRAFORM) fmt -recursive

validate: init
	$(TERRAFORM) validate

test: init
	$(TERRAFORM) test

# Optional: regenerate the README Inputs/Outputs tables with terraform-docs.
# Requires terraform-docs on PATH and the markers in README.md.
docs:
	terraform-docs markdown table --output-file README.md --output-mode inject .
