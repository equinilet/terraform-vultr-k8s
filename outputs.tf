###############################################################################
# Cluster
###############################################################################

output "id" {
  value       = vultr_kubernetes.this.id
  description = "VKE cluster ID."
}

output "label" {
  value       = vultr_kubernetes.this.label
  description = "VKE cluster label."
}

output "region" {
  value       = vultr_kubernetes.this.region
  description = "Region the cluster is deployed in."
}

output "kubernetes_version" {
  value       = vultr_kubernetes.this.version
  description = "Kubernetes version the cluster is running."
}

output "status" {
  value       = vultr_kubernetes.this.status
  description = "Overall status of the cluster."
}

output "endpoint" {
  value       = vultr_kubernetes.this.endpoint
  description = "Control plane endpoint of the cluster."
}

output "ip" {
  value       = vultr_kubernetes.this.ip
  description = "IP address of the control plane."
}

output "cluster_subnet" {
  value       = vultr_kubernetes.this.cluster_subnet
  description = "CIDR pods run on in this cluster."
}

output "service_subnet" {
  value       = vultr_kubernetes.this.service_subnet
  description = "CIDR services run on in this cluster."
}

output "firewall_group_id" {
  value       = vultr_kubernetes.this.firewall_group_id
  description = "ID of the Vultr firewall group managed by the cluster, if any."
}

output "ha_controlplanes" {
  value       = vultr_kubernetes.this.ha_controlplanes
  description = "Whether the cluster has highly available control planes."
}

###############################################################################
# Node pools
###############################################################################

output "default_node_pool" {
  description = "The cluster's default (inline) node pool."
  value = {
    id            = vultr_kubernetes.this.node_pools[0].id
    label         = vultr_kubernetes.this.node_pools[0].label
    plan          = vultr_kubernetes.this.node_pools[0].plan
    tag           = vultr_kubernetes.this.node_pools[0].tag
    node_quantity = vultr_kubernetes.this.node_pools[0].node_quantity
    auto_scaler   = vultr_kubernetes.this.node_pools[0].auto_scaler
    min_nodes     = vultr_kubernetes.this.node_pools[0].min_nodes
    max_nodes     = vultr_kubernetes.this.node_pools[0].max_nodes
    status        = vultr_kubernetes.this.node_pools[0].status
  }
}

output "additional_node_pool_ids" {
  value       = { for name, pool in vultr_kubernetes_node_pools.additional : name => pool.id }
  description = "IDs of the extra node pools, keyed the same as `additional_node_pools`."
}

###############################################################################
# VPC
###############################################################################

output "vpc_id" {
  value       = local.vpc_id
  description = "ID of the VPC the cluster runs in: the one passed in, or the one created by this module."
}

output "vpc_managed" {
  value       = local.create_vpc
  description = "True when the module created the VPC, false when an existing `vpc_id` was looked up."
}

output "vpc" {
  value       = local.vpc
  description = "Details of the VPC backing the cluster, whether created here or looked up."
}

###############################################################################
# Credentials
#
# These outputs deliberately do NOT read from the vultr_kubernetes resource. Its
# `kube_config`, `cluster_ca_certificate`, `client_certificate` and `client_key`
# attributes are deprecated upstream - "kubernetes certificate fields are no
# longer populated" - and that is literally true: the resource's read function
# makes zero d.Set calls for any of the four, so nothing ever populates or
# refreshes them.
#
# `vultr_kubernetes_kubeconfig` is the supported replacement: it re-reads on
# every plan, so a rotation is picked up on its own.
#
# It does NOT hand back client certificates, though. Vultr issues a kubeconfig
# whose user block carries a bearer *token* - there is no
# `client-certificate-data` / `client-key-data` in it - so the data source's
# `client_certificate` and `client_key` attributes are both empty strings.
# Passing those to the kubernetes and helm providers produces a client with a
# valid host and CA but no credentials whatsoever, and the API server answers
# as `User "system:anonymous"`:
#
#   namespaces "observability" is forbidden: User "system:anonymous" cannot get
#   resource "namespaces" in API group ""
#
# which reads like an RBAC problem and points nowhere near this file.
#
# So the token is what gets exposed. It is read out of the kubeconfig exactly the
# way the provider itself reads it: the API returns the kubeconfig base64
# encoded, and the provider's own getCertsFromKubeConfig base64-decodes it before
# unmarshalling. The CA output is unchanged - it is present and correct.
###############################################################################

data "vultr_kubernetes_kubeconfig" "this" {
  cluster_id = vultr_kubernetes.this.id
}

locals {
  # users[0] because a VKE kubeconfig carries exactly one user.
  kubeconfig = yamldecode(base64decode(data.vultr_kubernetes_kubeconfig.this.kube_config))
}

output "cluster_ca_certificate" {
  value       = data.vultr_kubernetes_kubeconfig.this.cluster_ca_certificate
  description = "Base64 encoded public certificate of the cluster certificate authority."
  sensitive   = true
}

output "client_token" {
  value       = local.kubeconfig.users[0].user.token
  description = "Bearer token used by clients to access the cluster."
  sensitive   = true
}
