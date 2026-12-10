---
name: terraform-vultr-k8s
description: Develop, validate, test, and release the terraform-vultr-k8s Terraform module (Vultr Kubernetes Engine cluster). Use when editing .tf files in this repository, running terraform fmt/validate/test, changing variables or outputs, or cutting a release tag for the public Terraform Registry.
---

# terraform-vultr-k8s

Standalone Terraform module (public registry: `equinilet/terraform-vultr-k8s/vultr`)
that provisions a managed Kubernetes cluster on Vultr Kubernetes Engine and
returns its kubeconfig.

## Layout

- `main.tf` — `required_version` + `required_providers` (only `vultr/vultr`).
- `k8s.tf` — `vultr_kubernetes` cluster and additional node pools.
- `vpc.tf` — create-or-lookup of the cluster VPC.
- `variables.tf` / `outputs.tf` — the public interface.
- `README.md` — registry-facing docs. Keep `## Outputs`, `## Resources`, and
  `## Minimal cluster` in sync with `outputs.tf` / `variables.tf`; refresh
  `## Cost` (and its "as of" date) when cost-affecting defaults change.

## Development loop

```sh
terraform fmt -recursive
terraform init
terraform validate
terraform test        # tests under tests/
```

There is no `apply` here: this is a library consumed by root modules. Exercise
it through a test or a throwaway consuming root.

## Non-obvious behavior

- **`ignore_changes` in `k8s.tf`** — `vpc_id` and `enable_firewall` are ForceNew
  and never read back; `node_pools[0].node_quantity` is owned by the
  cluster-autoscaler; `node_pools[0].plan` is ignored because the provider never
  reads it back after a resize. Removing an entry usually means
  "recreate the cluster" or "re-fight the autoscaler".
- **VKE auth is a bearer token, not a client certificate.** The provider's
  `client_certificate`/`client_key` are empty; `outputs.tf` reads the token from
  `vultr_kubernetes_kubeconfig`. Do not switch outputs back to the deprecated
  certificate fields.
- **`client_token` and `cluster_ca_certificate` are `sensitive = true`** and must
  stay that way.

## Releasing

1. Update `CHANGELOG.md`.
2. `git tag vX.Y.Z` (semver).
3. Push the tag; the public registry publishes it automatically.
