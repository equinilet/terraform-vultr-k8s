terraform {
  required_version = ">= 1.16"

  required_providers {
    vultr = {
      source  = "vultr/vultr"
      version = "2.33.1"
    }
  }
}

provider "vultr" {}

module "kubernetes_cluster" {
  source = "../../"

  providers = {
    vultr = vultr
  }

  name               = "example"
  region             = "lhr"
  kubernetes_version = "v1.37.1+1"
  node_pool_plan     = "vc2-1c-2gb"
}

output "cluster_id" {
  description = "ID of the provisioned VKE cluster."
  value       = module.kubernetes_cluster.id
}
