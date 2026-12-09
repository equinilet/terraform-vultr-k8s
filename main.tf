terraform {
  required_version = ">= 1.6"

  required_providers {
    # Only provider needed: the VPC, the cluster and its node pools are all
    # Vultr resources. Callers pass their vultr provider through with
    # `providers = { vultr = vultr }`.
    #
    # There is deliberately no helm/kubernetes here. Everything deployed *into*
    # the cluster lives in modules/kubernetes_base, which takes those providers
    # from its caller.
    # Must match the root module. 2.33.0 added the
    # `vultr_kubernetes_kubeconfig` data source used in outputs.tf.
    vultr = {
      source  = "vultr/vultr"
      version = "2.33.1"
    }
  }
}
