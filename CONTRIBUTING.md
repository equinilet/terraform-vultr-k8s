# Contributing to terraform-vultr-k8s

Thanks for your interest. This repository is a Terraform module that provisions
a managed Kubernetes cluster on Vultr Kubernetes Engine (VKE). It is published
to the public Terraform Registry as `equinilet/terraform-vultr-k8s/vultr` and
licensed under the [MIT License](LICENSE).

## Requirements

- Terraform `>= 1.16` (see `required_version` in `main.tf`).
- A Vultr API key (`VULTR_API_KEY`) only if you want to run a real `plan`/`apply`
  against an account. `validate` and the tests do not need one.

Optional, never required to contribute:

- `tflint` — extra static analysis
- `terraform-docs` — regenerate Inputs/Outputs tables
- `pre-commit` — run checks automatically on commit

## Development loop

```sh
# from the repo root
terraform fmt -recursive
terraform init          # fetches the vultr provider
terraform validate
```

There is no root configuration to `apply` here — this is a library. To exercise
it, write a throwaway root module that consumes it, or add a test under
`tests/` and run:

```sh
terraform test
```

## Conventions

- `main.tf` — `terraform` / `required_providers` block only.
- `k8s.tf` — the cluster and its node pools.
- `vpc.tf` — VPC create-or-lookup.
- `variables.tf` / `outputs.tf` — the public interface.

The module targets a single provider, `vultr/vultr`. Do not add
`helm`/`kubernetes` or other providers here — resources deployed *into* a
cluster belong to the consuming root module, not this one.

Keep the public interface deliberate:

- Every input needs a `description`, and a `validation` block wherever a value
  can be wrong.
- Sensitive outputs (`client_token`, `cluster_ca_certificate`) must stay
  `sensitive = true`.
- Changing, defaulting, or removing a variable or output is a breaking change
  for consumers — reflect it in the version you release.

## Load-bearing `ignore_changes`

`k8s.tf` carries a `lifecycle { ignore_changes = [...] }` block. Each entry has a
real reason (ForceNew provider fields that are never read back, state owned by
the cluster-autoscaler, and a provider that never reads node pool `plan` back
after a resize). Read
the comments before adding or removing an entry — "fixing" one of these usually
recreates the cluster or re-fights the autoscaler.

## Testing

Tests live in `tests/` using Terraform's native test framework (`.tftest.hcl`).
Prefer `plan`-based assertions: they need no Vultr account. Tests that require
real resources must be clearly marked and skipped by default.

## Releasing

The registry version *is* a git tag:

1. Update `CHANGELOG.md`.
2. `git tag vX.Y.Z` (semver, with the `v` prefix).
3. Push the tag; the registry picks it up automatically.

## Style

Run `terraform fmt`. Keep the README's `## Outputs` table (and any Inputs table)
in sync with `outputs.tf` / `variables.tf` — the README is the registry's
public face.
