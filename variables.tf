###############################################################################
# Cluster
###############################################################################

variable "name" {
  type = string

  description = <<-EOT
    Label for the cluster. Also forms the default node pool label unless
    `node_pool_label` is set explicitly.
  EOT
}

variable "region" {
  type = string

  description = <<-EOT
    Vultr region the cluster is deployed in, e.g. lhr, ams, fra, cdg.

    Required, with no default: what is available varies by region, and a wrong
    value here tends to fail late. Check the region first with
    GET https://api.vultr.com/v2/regions - its `options` list tells you whether
    `kubernetes` is offered and which block storage classes exist there.
  EOT
}

variable "kubernetes_version" {
  type = string

  description = <<-EOT
    Kubernetes version for the cluster.

    Required, with no default: VKE retires versions, and a version that was
    valid when this module was written will eventually be rejected at apply
    time. The list is global, not per-region - `region` is not a parameter:

      GET https://api.vultr.com/v2/kubernetes/versions

    Note this is not the same as the version a cluster is already running: an
    existing cluster can be pinned to a retired version as long as it is only
    being matched, not created.
  EOT
}

variable "ha_controlplanes" {
  type    = bool
  default = false

  description = "Run multiple, highly available control planes. Costs extra, so off by default."
}

variable "enable_firewall" {
  type    = bool
  default = true

  description = <<-EOT
    Create the cluster with a Vultr managed firewall group. Enabled by default;
    disable only if you restrict node access another way (e.g. VPC firewall
    rules). Changing this recreates the cluster.
  EOT
}

variable "vpc_id" {
  type    = string
  default = null

  description = <<-EOT
    Existing VPC to run the cluster in. When null the module creates a
    dedicated VPC; when set the VPC is looked up and reused, and the
    `vpc_*` creation settings below are ignored.
  EOT
}

variable "vpc_description" {
  type    = string
  default = null

  description = <<-EOT
    Description of the VPC created when `vpc_id` is null. Defaults to
    "<name>-vpc". Ignored when `vpc_id` is set.
  EOT
}

###############################################################################
# Cluster OIDC
###############################################################################

variable "oidc_issuer_url" {
  type    = string
  default = null

  description = "URL of the OIDC provider that issues authentication tokens."
}

variable "oidc_client_id" {
  type    = string
  default = null

  description = "Client ID assigned to the cluster by the OIDC provider."
}

variable "oidc_username_claim" {
  type    = string
  default = null

  description = "OIDC token claim that identifies the end user's username."
}

variable "oidc_groups_claim" {
  type    = string
  default = null

  description = "OIDC token claim that contains the user's group memberships."
}

###############################################################################
# Default node pool
#
# vultr_kubernetes only supports a single inline node pool (tagged
# `tf-vke-default`). Extra pools go through `additional_node_pools`.
###############################################################################

variable "node_pool_label" {
  type    = string
  default = null

  description = "Label used as a prefix for nodes in the default node pool. Defaults to \"<name>-default\"."
}

variable "node_pool_plan" {
  type = string

  description = <<-EOT
    Plan (instance type) for the default node pool, e.g. vc2-2c-4gb.

    Required, with no default: the plan families on offer differ by region, so
    a plan that works in one region can simply not exist in another. Check with
    GET https://api.vultr.com/v2/plans and look for the region in each plan's
    `locations` list. VKE also requires at least 1 vCPU and 2 GB of RAM.
  EOT
}

variable "node_pool_quantity" {
  type    = number
  default = 1

  description = "Number of nodes in the default node pool."
}

variable "node_pool_auto_scaler" {
  type    = bool
  default = false

  description = "Enable the autoscaler on the default node pool."
}

variable "node_pool_min_nodes" {
  type    = number
  default = 1

  description = "Minimum node count used by the default node pool autoscaler."
}

variable "node_pool_max_nodes" {
  type    = number
  default = 1

  description = "Maximum node count used by the default node pool autoscaler."
}

variable "node_pool_user_data" {
  type      = string
  default   = null
  sensitive = true

  description = "Base64 encoded cloud-init user data applied to nodes in the default node pool."
}

variable "node_pool_labels" {
  type    = map(string)
  default = {}

  description = "Kubernetes labels applied to every node in the default node pool."
}

variable "node_pool_taints" {
  type = list(object({
    key    = string
    value  = string
    effect = string
  }))
  default = []

  description = "Kubernetes taints applied to every node in the default node pool."

  validation {
    condition = alltrue([
      for taint in var.node_pool_taints :
      contains(["NoSchedule", "PreferNoSchedule", "NoExecute"], taint.effect)
    ])
    error_message = "Each node_pool_taints effect must be one of: NoSchedule, PreferNoSchedule, NoExecute."
  }
}

###############################################################################
# Additional node pools
###############################################################################

variable "additional_node_pools" {
  type = map(object({
    label         = string
    plan          = string
    node_quantity = number
    auto_scaler   = optional(bool, false)
    min_nodes     = optional(number, 1)
    max_nodes     = optional(number, 1)
    user_data     = optional(string)
    tag           = optional(string)
    labels        = optional(map(string), {})
    taints = optional(list(object({
      key    = string
      value  = string
      effect = string
    })), [])
  }))
  default = {}

  description = <<-EOT
    Extra node pools to create on top of the default one, keyed by pool name,
    e.g. { gpu = { label = "gpu", plan = "vcg-a16-1c-2gb", node_quantity = 1 } }.
  EOT

  validation {
    condition = alltrue(flatten([
      for pool in values(var.additional_node_pools) : [
        for taint in pool.taints :
        contains(["NoSchedule", "PreferNoSchedule", "NoExecute"], taint.effect)
      ]
    ]))
    error_message = "Each additional_node_pools taint effect must be one of: NoSchedule, PreferNoSchedule, NoExecute."
  }
}
