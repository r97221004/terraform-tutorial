provider "google" {
  project = var.project_id
}

# Another team manages this bucket. Terraform only reads it.
data "google_storage_bucket" "shared" {
  name = var.shared_bucket
}

# This file is ours. It goes into their bucket.
resource "google_storage_bucket_object" "note" {
  bucket  = data.google_storage_bucket.shared.name
  name    = "note.txt"
  content = "This bucket is in ${data.google_storage_bucket.shared.location}.\n"
}

output "bucket_location" {
  value = data.google_storage_bucket.shared.location
}
