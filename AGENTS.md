# Agent instructions — terraform-vultr-k8s

## What this repo is

A standalone Terraform module that provisions a managed Kubernetes cluster on
Vultr Kubernetes Engine (VKE). Published to the public Terraform Registry as
`equinilet/terraform-vultr-k8s/vultr`. MIT-licensed.

It is a **library, not a root configuration**: there is nothing to `apply` here
and no `kubectl`/`helm`. Root modules consume this module; everything deployed
*into* a cluster lives in those root modules, not here.

## One rule

Do not change the module's public interface (variables, outputs, defaults)
lightly. Every such change is breaking for consumers and must ship in a newly
tagged release. Keep the README in sync with the code:

- `## Outputs` and `## Resources` must match `outputs.tf` / `variables.tf` — when
  you add, remove, rename, or re-default a variable, update its row under the
  right resource.
- If a cost-affecting default changes (plans, node counts, HA), refresh the
  `## Cost` section and bump its "as of" date.
- If a cluster default changes (e.g. `enable_firewall`), update the
  `## Minimal cluster` table too.
- Record every behavior, default, or public-interface change in `CHANGELOG.md`
  under `[Unreleased]` (Added / Changed / Fixed / Security).

## Development loop

```sh
terraform fmt -recursive
terraform init
terraform validate
terraform test
```

## Non-obvious facts — do not "fix" without understanding

- `k8s.tf` has a `lifecycle { ignore_changes = [...] }` block. Every entry is
  load-bearing; read the comments. Removing one typically recreates the cluster
  or re-fights the cluster-autoscaler.
- VKE authenticates with a **bearer token, not client certificates**. The
  provider's `client_certificate` / `client_key` are empty strings; `outputs.tf`
  reads the token from the `vultr_kubernetes_kubeconfig` data source. Do not
  switch outputs back to the deprecated certificate attributes.
- `client_token` and `cluster_ca_certificate` are `sensitive = true`; keep them
  sensitive.
- The module targets a single provider (`vultr/vultr`). Do not add
  `helm`/`kubernetes` providers here.

## Releasing

Release == git tag. Update `CHANGELOG.md`, then `git tag vX.Y.Z` (semver) and
push the tag; the registry publishes it automatically.
