# Every main kind of block in one file, as a tour.
# Terraform reads every .tf file in a directory as one configuration, so these
# blocks could just as well be split across several files.

terraform {
  required_version = ">= 1.10"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 8.0"
    }
  }
}

provider "google" {
  project = var.project_id
  region  = "us-central1"
}

variable "project_id" {
  type        = string
  description = "The GCP project to create resources in."
}

variable "bucket_name" {
  type        = string
  description = "Name of the bucket to create. Bucket names are global."
  default     = "my-default-bucket-name"
}

locals {
  bucket_labels = {
    managed-by = "terraform"
    team       = "data"
  }
}

resource "google_storage_bucket" "my_bucket" {
  name                        = var.bucket_name
  location                    = "US-CENTRAL1"
  uniform_bucket_level_access = true
  labels                      = local.bucket_labels
}

# Reads a bucket that something else manages. Plan fails unless it exists.
data "google_storage_bucket" "my_external_bucket" {
  name = "not-managed-by-us"
}

output "bucket_url" {
  value = google_storage_bucket.my_bucket.url
}

output "external_bucket_location" {
  value = data.google_storage_bucket.my_external_bucket.location
}

module "my_module" {
  source = "./modules/example"
}
