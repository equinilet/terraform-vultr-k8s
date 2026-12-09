locals {
  cluster_label = var.name

  node_pool_label = coalesce(var.node_pool_label, "${var.name}-default")
}

resource "vultr_kubernetes" "this" {
  label   = local.cluster_label
  region  = var.region
  version = var.kubernetes_version

  ha_controlplanes = var.ha_controlplanes
  enable_firewall  = var.enable_firewall
  vpc_id           = local.vpc_id

  oidc_issuer_url     = var.oidc_issuer_url
  oidc_client_id      = var.oidc_client_id
  oidc_username_claim = var.oidc_username_claim
  oidc_groups_claim   = var.oidc_groups_claim

  # vultr_kubernetes only accepts a single inline node pool.
  node_pools {
    label         = local.node_pool_label
    plan          = var.node_pool_plan
    node_quantity = var.node_pool_quantity

    auto_scaler = var.node_pool_auto_scaler
    min_nodes   = var.node_pool_min_nodes
    max_nodes   = var.node_pool_max_nodes

    user_data = var.node_pool_user_data

    dynamic "labels" {
      for_each = var.node_pool_labels

      content {
        key   = labels.key
        value = labels.value
      }
    }

    dynamic "taints" {
      for_each = var.node_pool_taints

      content {
        key    = taints.value.key
        value  = taints.value.value
        effect = taints.value.effect
      }
    }
  }

  lifecycle {
    ignore_changes = [
      # `vpc_id` is ForceNew in the provider, and Vultr's update API cannot move
      # a cluster between VPCs, so a change here can only ever mean "destroy the
      # cluster and build a new one".
      #
      # Adopting an existing cluster is exactly the case that trips this: the
      # provider never reads vpc_id back, so imported state has it unset and any
      # resolved value looks like a change.
      #
      # Ignoring it does not affect creation - a new cluster is still built in
      # the VPC resolved in vpc.tf.
      vpc_id,

      # `enable_firewall` is ForceNew too, and the provider never reads it back
      # either - it only exposes the computed `firewall_group_id`. So state holds
      # null while config supplies the `false` default, and that null -> false
      # shows up as a ForceNew difference.
      #
      # Terraform only surfaces it once something else on this resource needs
      # updating, at which point it turns that ordinary update into a full
      # destroy-and-recreate of the cluster. Verified: ignoring it changes
      # "1 to destroy" into "0 to destroy" while the node pool change stays.
      enable_firewall,

      # The Vultr cloud provider used by the cluster-autoscaler writes
      # node_quantity as it scales, so this is a live value, not configuration.
      # Left managed, every plan fights the autoscaler and an apply resizes the
      # pool behind its back - which is how the pool ended up pinned at one node
      # with the autoscaler unable to schedule.
      #
      # min_nodes / max_nodes stay managed: those are the bounds, and they are
      # what the autoscaler reads.
      node_pools[0].node_quantity,

      # The vultr provider is a local dev build (~/go/bin) and never reads the
      # node pool `plan` back after a resize: the infra cluster's default pool is
      # resized to vc2-4c-8gb on Vultr, but every plan still shows
      # `vc2-2c-4gb -> vc2-4c-8gb` and every apply re-runs the resize with no
      # effect on state. Ignore it so apply stops re-attempting the resize; drop
      # this once the provider is fixed (MES-536).
      node_pools[0].plan,
    ]
  }
}

resource "vultr_kubernetes_node_pools" "additional" {
  for_each = var.additional_node_pools

  cluster_id = vultr_kubernetes.this.id

  label         = each.value.label
  plan          = each.value.plan
  node_quantity = each.value.node_quantity

  auto_scaler = each.value.auto_scaler
  min_nodes   = each.value.min_nodes
  max_nodes   = each.value.max_nodes

  user_data = each.value.user_data
  tag       = each.value.tag

  dynamic "labels" {
    for_each = each.value.labels

    content {
      key   = labels.key
      value = labels.value
    }
  }

  dynamic "taints" {
    for_each = each.value.taints

    content {
      key    = taints.value.key
      value  = taints.value.value
      effect = taints.value.effect
    }
  }

  lifecycle {
    # Same reason as the default node pool: the autoscaler owns the live node
    # count, so Terraform should not try to reset it on every apply.
    ignore_changes = [node_quantity]
  }
}
