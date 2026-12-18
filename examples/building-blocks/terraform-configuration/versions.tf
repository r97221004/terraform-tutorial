# The terraform block: settings for Terraform itself, read before anything else.
# Only literal values are allowed here: no variables, locals, or references.

terraform {
  # Which Terraform versions can run this configuration.
  required_version = ">= 1.10"

  # Which providers it needs, where to download them, and which versions.
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 8.0"
    }
  }

  # No backend block yet, so state goes to a local terraform.tfstate file.
  # Part 3 adds one in Exercise: Setting Up a Remote GCS Backend.
}
