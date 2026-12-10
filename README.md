# terraform-vultr-k8s

Standalone Terraform module that provisions a managed Kubernetes cluster on
**Vultr Kubernetes Engine (VKE)** and hands back its kubeconfig, ready to feed
into the Kubernetes and Helm providers.

It targets VKE via the
[`vultr/vultr`](https://registry.terraform.io/providers/vultr/vultr/latest)
provider, so `vultr` is the only provider the module requires from its caller
(passed through with `providers = { vultr = vultr }`).

Terraform calls the cluster inline node pool `tf-vke-default`; VKE only accepts
one node pool on cluster creation, so any further pools are created with the
`vultr_kubernetes_node_pools` resource through `additional_node_pools`.

## VPC

The cluster always runs in a VPC, resolved from `vpc_id`:

| `vpc_id` | Behaviour |
|---|---|
| unset (default) | The module creates a dedicated `vultr_vpc` in `region`, described as `vpc_description` (default `<name>-vpc`). |
| set | The VPC is looked up with a `vultr_vpc` data source and reused. Nothing is created, and `vpc_description` / `vpc_subnet` / `vpc_subnet_mask` are ignored. |

`v4_subnet` and `v4_subnet_mask` are Computed+Optional in the provider, so
leaving `vpc_subnet` / `vpc_subnet_mask` unset lets Vultr assign a subnet, and
an imported VPC whose subnet is left unset stays drift-free.

### Choosing a `vpc_subnet`

**Usually you don't.** Leave it null and Vultr picks a range — that is exactly
what VKE does on its own: [the Vultr FAQ](https://docs.vultr.com/products/compute/kubernetes/faq)
says *"If you do not select an existing VPC, VKE will automatically provision a
new VPC in the same location by default."* VKE-assigned VPCs are `/20`s, e.g.
`10.8.96.0/20`.

Set it only when the range has to be predictable, which in practice means you
need it to not collide with something:

- peering the VPC, or reaching it over VPN from on-prem or another cloud
- running several clusters that route to each other
- fitting an existing company IP plan

When you do pick one, it must satisfy all of:

| Rule | Why |
|---|---|
| RFC1918 only — `10.0.0.0/8`, `172.16.0.0/12`, `192.168.0.0/16` | [Vultr requires it](https://docs.vultr.com/products/network/vpc-networks/faq) for VPC networks |
| Avoid `10.244.0.0/16` and `10.96.0.0/12` | VKE's own pod (Calico) and service CIDRs — Vultr-assigned, not configurable. **Not machine-checked** — see below |
| Avoid ranges that *contain* those two | e.g. `10.0.0.0/8` swallows both. Also not checked |
| Don't overlap other VPCs in the account/location | max **5 VPCs per Vultr location** |
| Don't overlap anything you'll peer or tunnel with | overlapping RFC1918 is the usual cause of "the route exists but nothing flows" |

There is no validation for the overlap rules. Terraform core has no
CIDR-containment function (`cidrhost`, `cidrnetmask`, `cidrsubnet` only), so
enforcing it would mean hand-rolled integer arithmetic in the module. The rules
are documented rather than enforced.

To see what is already in use:

```sh
# existing VPCs and their ranges
curl -H "Authorization: Bearer $VULTR_API_KEY" https://api.vultr.com/v2/vpcs

# a cluster's reserved pod/service CIDRs
curl -H "Authorization: Bearer $VULTR_API_KEY" \
  https://api.vultr.com/v2/kubernetes/clusters/<cluster-id>
```

The module also exposes these back as `cluster_subnet` and `service_subnet`
outputs once the cluster exists.

> **`vpc_id` is ForceNew and changes are ignored.** The provider marks `vpc_id`
> as ForceNew, and Vultr's update API cannot move a cluster between VPCs — so a
> change would mean destroying the cluster and building a new one. The cluster
> resource therefore carries `ignore_changes = [vpc_id]`. This only suppresses
> *changes*: a newly created cluster is still built in the resolved VPC.

## Minimal cluster

`name`, `region`, `kubernetes_version` and `node_pool_plan` are required; every
other input has a default. With just those four set the module creates the
smallest cluster VKE accepts:

| | |
|---|---|
| Region | whatever `region` you pass (e.g. `lhr`) |
| Kubernetes version | whatever `kubernetes_version` you pass |
| Control planes | single (no HA) |
| Managed firewall | on (Vultr managed firewall) |
| Node pools | one, labelled `<name>-default` |
| Nodes | 1 |
| Node plan | whatever `node_pool_plan` you pass (e.g. `vc2-1c-2gb` — 1 vCPU / 2 GB / 55 GB SSD) |
| Autoscaler | off |

See [Cost](#cost) for a pricing estimate of the default cluster.

## High availability

`ha_controlplanes` defaults to `false` — a single control plane — to keep costs
down for development and staging. For production, set `ha_controlplanes = true`
so a control-plane failure doesn't take the cluster's API down; it costs extra.

## Cost

Estimated monthly cost of a cluster created with the defaults — one worker node
on the smallest plan (`vc2-1c-2gb`), a single control plane, managed firewall on
— **as of December 2026**:

| Component | Est. monthly cost |
|---|---|
| Control plane (single) | ~$10 |
| 1× worker node (`vc2-1c-2gb`) | ~$10 |
| **Total** | **~$20/month** |

What moves this number:

- `node_pool_plan` / `node_pool_quantity` and `additional_node_pools` scale the
  worker cost per node, per plan.
- `ha_controlplanes = true` runs three control planes instead of one.
- `region` — Vultr instance pricing varies by location.

Prices are estimates and change over time; confirm against Vultr's current
pricing before relying on them.

## Usage

```hcl
module "kubernetes_cluster" {
  source  = "equinilet/terraform-vultr-k8s/vultr"
  version = "0.1.0"

  providers = {
    vultr = vultr
  }

  name               = "example"
  region             = "lhr"
  kubernetes_version = "v1.37.1+1"
  node_pool_plan     = "vc2-1c-2gb"
}
```

To iterate against a local checkout of this repository, point `source` at the
local path or a git ref instead of the registry:

```hcl
  source = "../terraform-vultr-k8s"
  # or
  source = "git::ssh://git@github.com/equinilet/terraform-vultr-k8s.git?ref=feature-branch"
```

### Larger cluster

```hcl
module "kubernetes_cluster" {
  source  = "equinilet/terraform-vultr-k8s/vultr"
  version = "0.1.0"

  providers = {
    vultr = vultr
  }

  name = "example"
  region               = "fra"
  kubernetes_version   = "v1.37.1+1"
  ha_controlplanes     = true
  enable_firewall      = true

  node_pool_plan          = "vc2-2c-4gb"
  node_pool_quantity      = 3
  node_pool_auto_scaler   = true
  node_pool_min_nodes     = 3
  node_pool_max_nodes     = 6
  node_pool_labels        = { role = "general" }

  additional_node_pools = {
    workload = {
      label         = "workload"
      plan          = "vc2-2c-4gb"
      node_quantity = 2
      taints = [{
        key    = "dedicated"
        value  = "workload"
        effect = "NoSchedule"
      }]
    }
  }
}
```

### Using the kubeconfig

Credentials are sensitive, so they never land in plan output. Feed them straight
into the Kubernetes and Helm providers:

```hcl
provider "kubernetes" {
  host                   = "https://${module.kubernetes_cluster.endpoint}:6443"
  cluster_ca_certificate = base64decode(module.kubernetes_cluster.cluster_ca_certificate)

  # VKE issues a bearer token, not a client certificate: the data source's
  # client_certificate / client_key attributes are empty strings, so passing
  # them leaves the provider unauthenticated and the API server answers as
  # `User "system:anonymous"`. Pass the token.
  token = module.kubernetes_cluster.client_token
}
```

If you need a kubeconfig file rather than provider arguments - for `kubectl`, or
for a CI job - compose one from the same values: a `clusters` entry carrying
`server` and `certificate-authority-data`, and a `users` entry carrying `token`.

## `kubernetes_version`

`kubernetes_version` is required. VKE only accepts versions it still offers, so
a version pinned in calling code will eventually be rejected at apply. List the
valid values with:

```sh
curl -H "Authorization: Bearer $VULTR_API_KEY" https://api.vultr.com/v2/kubernetes/versions
```

## Security

Secure by default where the module can be; the rest is your responsibility:

- **Managed firewall is on by default** (`enable_firewall = true`). Vultr then
  provisions the firewall group the cluster needs (control plane ↔ node, node ↔
  node). Only set `enable_firewall = false` deliberately — it leaves nodes on
  Vultr's default network posture, and the flag is ForceNew.
- **`client_token` and `cluster_ca_certificate` are cluster credentials.** The
  token is a long-lived cluster-admin bearer token. Both outputs are `sensitive`
  (never in plan output), but they *are* written to Terraform state. Protect the
  state file, don't commit or log it, and rotate the token if it leaks.
- **`node_pool_user_data` (cloud-init) runs as root on every node** and is stored
  in state. Never put secrets — keys, tokens, join credentials — in it. The same
  applies to `additional_node_pools[].user_data`, which is *not* marked
  `sensitive` because it is nested inside a map.
- **Worker nodes get public IPv4 addresses.** For tighter ingress, attach VPC
  firewall rules for only the ports you expose (e.g. NodePort `30000-32767`).
  The pod (`cluster_subnet`) and service (`service_subnet`) CIDRs are
  Vultr-assigned, so treat them as shared, not private, ranges.
- **OIDC is off by default.** If you enable it (`oidc_issuer_url` etc.), get the
  issuer and client configuration right — a misconfigured OIDC setup weakens
  cluster authentication.

### Managed firewall vs VPC firewall rules

This module enables VKE's **managed firewall** but does **not** create VPC
firewall rules. They are different things:

- **Managed firewall** (`enable_firewall = true`) — Vultr provisions the rules
  the cluster needs to run: control plane ↔ node and node ↔ node traffic. It
  guards the cluster's own plumbing, not what you choose to expose.
- **VPC firewall rules** (`vultr_firewall_group` / `vultr_firewall_rule`) — these
  are **not managed by this module**. They are the fine-grained, source-restricted
  rules you add in your own root configuration.

You need VPC firewall rules whenever the cluster exposes something that must be
restricted by source:

- a NodePort service (`30000-32767`) reachable from the internet
- SSH access to nodes, limited to a bastion or VPN range
- any workload that must only be reachable from specific IPs or peered networks

Without them, the managed firewall lets the cluster run, but anything you publish
(a `LoadBalancer` service, a NodePort, node SSH) is only as restricted as the
service itself — add `vultr_firewall_group` / `vultr_firewall_rule` resources in
your root module to lock it down.

## Resources

Inputs grouped by the resource they configure.

### `vultr_kubernetes` (cluster + default node pool)

| Variable | Meaning | Default |
|---|---|---|
| `name` | Cluster label; also forms the default node pool label. | required |
| `region` | Vultr region to deploy into. | required |
| `kubernetes_version` | Kubernetes version offered by VKE. | required |
| `ha_controlplanes` | Run a highly available control plane. | `false` |
| `enable_firewall` | Vultr managed firewall group for the cluster. | `true` |
| `vpc_id` | Existing VPC to run in; `null` creates a dedicated one. | `null` |
| `oidc_issuer_url` | OIDC issuer URL. | `null` |
| `oidc_client_id` | OIDC client ID. | `null` |
| `oidc_username_claim` | OIDC username claim. | `null` |
| `oidc_groups_claim` | OIDC groups claim. | `null` |
| `node_pool_label` | Label prefix for default-pool nodes. | `null` → `<name>-default` |
| `node_pool_plan` | Plan (instance type) for the default pool. | required |
| `node_pool_quantity` | Number of nodes in the default pool. | `1` |
| `node_pool_auto_scaler` | Enable the autoscaler on the default pool. | `false` |
| `node_pool_min_nodes` | Autoscaler minimum for the default pool. | `1` |
| `node_pool_max_nodes` | Autoscaler maximum for the default pool. | `1` |
| `node_pool_user_data` | Base64 cloud-init user data (sensitive). | `null` |
| `node_pool_labels` | Labels applied to default-pool nodes. | `{}` |
| `node_pool_taints` | Taints applied to default-pool nodes. | `[]` |

### `vultr_kubernetes_node_pools` (additional node pools)

Each entry in `additional_node_pools` is keyed by pool name; every key below is a
field of that entry.

| Key | Meaning | Default |
|---|---|---|
| `label` | Node-pool label. | required |
| `plan` | Plan (instance type) for the pool. | required |
| `node_quantity` | Number of nodes. | required |
| `auto_scaler` | Enable the autoscaler. | `false` |
| `min_nodes` | Autoscaler minimum. | `1` |
| `max_nodes` | Autoscaler maximum. | `1` |
| `user_data` | Base64 cloud-init user data. | `null` |
| `tag` | Vultr tag applied to pool nodes. | `null` |
| `labels` | Node labels. | `{}` |
| `taints` | Node taints. | `[]` |

### `vultr_vpc` / `data.vultr_vpc` (VPC)

| Variable | Meaning | Default |
|---|---|---|
| `vpc_id` | `null` creates a dedicated VPC; set reuses an existing one. | `null` |
| `vpc_description` | Description of the VPC this module creates. | `null` → `<name>-vpc` |
| `region` | Region of the created VPC (same as the cluster). | required |

## Outputs

| Name | Description |
|---|---|
| `id` | VKE cluster ID |
| `label` | Cluster label |
| `region` | Region |
| `kubernetes_version` | Version actually running |
| `status` | Cluster status |
| `endpoint` | Control plane endpoint |
| `ip` | Control plane IP |
| `cluster_subnet` | Pod CIDR |
| `service_subnet` | Service CIDR |
| `firewall_group_id` | Managed firewall group ID |
| `ha_controlplanes` | Whether control planes are HA |
| `default_node_pool` | Default node pool (id, label, plan, tag, quantity, autoscaler, status) |
| `additional_node_pool_ids` | Map of extra node pool name → ID |
| `vpc_id` | ID of the VPC the cluster runs in |
| `vpc_managed` | `true` when the module created the VPC, `false` when an existing one was looked up |
| `vpc` | VPC details (id, region, description, v4_subnet, v4_subnet_mask) |
| `cluster_ca_certificate` | Cluster CA, base64 (sensitive) |
| `client_token` | Bearer token used to authenticate to the cluster (sensitive) |

## Importing an existing cluster

Existing VKE clusters can be adopted instead of recreated. The cluster must
already carry a node pool tagged `tf-vke-default` that matches the
`node_pool_*` inputs. If the cluster's VPC is also managed here, import it into
the VPC resource the module would have created — which means leaving `vpc_id`
unset:

```sh
terraform import module.kubernetes_cluster.vultr_kubernetes.this <cluster-id>
terraform import 'module.kubernetes_cluster.vultr_vpc.this[0]' <vpc-id>
```

The provider never reads `vpc_id` back, so imported cluster state has it unset;
`ignore_changes` on the cluster is what keeps that from planning a replacement.

Pin `vpc_description` to the value Vultr reports for an imported VPC. The
provider reads the description back and it is not Computed, so leaving it unset
would plan to overwrite Vultr's value with the module default (Vultr names
VKE-created VPCs `VKE_Network_<cluster-id>`). `vpc_subnet` and
`vpc_subnet_mask` can safely be left unset.
