terraform {
  required_version = ">= 1.10"

  required_providers {
    random = {
      source  = "hashicorp/random"
      version = "~> 3.0"
    }
  }

  # The local backend, with the state file in a folder of its own instead of
  # the default ./terraform.tfstate. Change the path to try a migration.
  backend "local" {
    path = "state/terraform.tfstate"
  }
}
