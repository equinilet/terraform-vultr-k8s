terraform {
  required_version = ">= 1.16"

  required_providers {
    # Only provider needed: the VPC, the cluster and its node pools are all
    # Vultr resources. Callers pass their vultr provider through with
    # `providers = { vultr = vultr }`.
    #
    # There is deliberately no helm/kubernetes here. Everything deployed *into*
    # the cluster is a consuming root module's concern, not this module's.
    #
    # Floor at 2.33: that's when `vultr_kubernetes_kubeconfig` (used in
    # outputs.tf) was added. Accept anything newer in the 2.x line.
    vultr = {
      source  = "vultr/vultr"
      version = "~> 2.33"
    }
  }
}
