terraform {
  required_version = ">= 1.10"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 8.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.0"
    }
  }

  # A partial configuration: the settings come from outside, at init time.
  #   terraform init \
  #     -backend-config=dev.gcs.tfbackend \
  #     -backend-config="bucket=$TF_VAR_project_id-tfstate"
  backend "gcs" {}
}
