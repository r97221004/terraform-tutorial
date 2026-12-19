# Bucket names are global across all of Google Cloud, so add a random suffix.
resource "random_id" "bucket_suffix" {
  byte_length = 6
}

resource "google_storage_bucket" "example_bucket" {
  name                        = "example-bucket-${random_id.bucket_suffix.hex}"
  location                    = "US-CENTRAL1"
  uniform_bucket_level_access = true
}
