# Local stand-ins: terraform_data is built into Terraform and creates
# nothing real, so every meta-argument can be tried for free.

# count: identical copies, numbered from 0.
resource "terraform_data" "worker" {
  count = 2

  input = "worker-${count.index}"
}

# for_each: one copy per entry, each with its own settings.
resource "terraform_data" "bucket" {
  for_each = {
    assets = "STANDARD"
    logs   = "NEARLINE"
  }

  input = "${each.key} uses ${each.value}"
}

# Changing triggers_replace replaces the resource, as changing a VM's boot
# image does.
resource "terraform_data" "server" {
  triggers_replace = "ubuntu-22.04"
}

# lifecycle: refuse any plan that would destroy this.
resource "terraform_data" "database" {
  lifecycle {
    prevent_destroy = true
  }
}
