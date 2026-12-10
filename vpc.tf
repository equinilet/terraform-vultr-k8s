locals {
  # No VPC supplied means the module owns one, so create it. A supplied VPC
  # belongs to the caller (shared with other workloads, or created outside
  # Terraform) and is only looked up.
  create_vpc = var.vpc_id == null

  vpc_id = local.create_vpc ? one(vultr_vpc.this[*].id) : one(data.vultr_vpc.this[*].id)

  # Same shape from either source, so consumers get one consistent object.
  vpc = local.create_vpc ? {
    id             = one(vultr_vpc.this[*].id)
    region         = one(vultr_vpc.this[*].region)
    description    = one(vultr_vpc.this[*].description)
    v4_subnet      = one(vultr_vpc.this[*].v4_subnet)
    v4_subnet_mask = one(vultr_vpc.this[*].v4_subnet_mask)
    } : {
    id             = one(data.vultr_vpc.this[*].id)
    region         = one(data.vultr_vpc.this[*].region)
    description    = one(data.vultr_vpc.this[*].description)
    v4_subnet      = one(data.vultr_vpc.this[*].v4_subnet)
    v4_subnet_mask = one(data.vultr_vpc.this[*].v4_subnet_mask)
  }
}

# Caller passed a VPC: look it up, so a typo'd id fails loudly instead of
# silently building a second VPC alongside theirs.
data "vultr_vpc" "this" {
  count = local.create_vpc ? 0 : 1

  # vultr_vpc has no id argument; the data source requires a filter block.
  filter {
    name   = "id"
    values = [var.vpc_id]
  }
}

# No VPC supplied: create a dedicated one for this cluster.
#
# v4_subnet and v4_subnet_mask are Computed+Optional in the provider, so
# leaving them null lets Vultr assign a subnet and keeps an imported VPC
# drift-free when its subnet is left unset here.
resource "vultr_vpc" "this" {
  count = local.create_vpc ? 1 : 0

  region      = var.region
  description = coalesce(var.vpc_description, "${var.name}-vpc")

  lifecycle {
    ignore_changes = [
      description
    ]
  }
}
