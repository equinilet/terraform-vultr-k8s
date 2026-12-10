# Plan-only smoke test: exercises the module against a mocked `vultr` provider so
# no Vultr account or API key is required. The plan must succeed against a
# minimal valid configuration; any configuration error in the module fails it.
#
# Note: this deliberately avoids `plan`/`state` introspection in assertions —
# those symbols are reserved on newer Terraform dev builds.

mock_provider "vultr" {}

run "minimal" {
  command = plan

  variables {
    name               = "test"
    region             = "lhr"
    kubernetes_version = "v1.37.1+1"
    node_pool_plan     = "vc2-1c-2gb"
  }
}
