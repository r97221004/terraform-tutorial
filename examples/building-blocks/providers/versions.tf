terraform {
  required_version = ">= 1.10"

  required_providers {
    # The local name, google, matches the prefix of the resource types
    # (google_compute_network, ...). Terraform allows any name here, but
    # only a matching one keeps the code clear.
    google = {
      source  = "hashicorp/google"
      version = "~> 8.0"
    }
  }
}
