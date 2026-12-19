# Stand-ins for the resources in the chapter's diagram. Each terraform_data
# only sleeps on your machine, so you can watch the order for free.

resource "terraform_data" "vpc" {
  provisioner "local-exec" {
    command = "sleep 3"
  }
}

resource "terraform_data" "service_account" {
  provisioner "local-exec" {
    command = "sleep 1"
  }
}

# Refers to nothing, and nothing refers to it.
resource "terraform_data" "bucket" {
  provisioner "local-exec" {
    command = "sleep 1"
  }
}

resource "terraform_data" "database" {
  input = terraform_data.vpc.id

  provisioner "local-exec" {
    command = "sleep 2"
  }
}

resource "terraform_data" "web_server" {
  input = [terraform_data.vpc.id, terraform_data.service_account.id]

  provisioner "local-exec" {
    command = "sleep 2"
  }
}
