---
name: Bug report
about: Something in the module doesn't behave as expected
title: ""
labels: bug
assignees: ""
---

## Versions

- Module version / tag:
- Terraform version:
- `vultr/vultr` provider version:

## What happened

<!-- Clear description of the unexpected behavior. -->

## What you expected

## Steps to reproduce

<!-- Minimal module block + variable values. Avoid pasting secrets. -->

```hcl
module "kubernetes_cluster" {
  source  = "equinilet/terraform-vultr-k8s/vultr"
  version = ""

  providers = { vultr = vultr }

  name = ""
  # ...
}
```

## Terraform output

<!-- `terraform plan` / `apply` error, redacted. -->
