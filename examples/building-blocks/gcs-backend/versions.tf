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

  # State goes to a Cloud Storage bucket you create first. Backend settings
  # can't use variables, so put your own bucket name here: your project ID
  # followed by -tfstate.
  backend "gcs" {
    bucket = "tf-tutorial-3fa9c1-tfstate"
    prefix = "gcs-backend"
  }
}
