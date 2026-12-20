# Bucket names are global across all of Google Cloud, so add a random suffix.
resource "random_id" "bucket_suffix" {
  byte_length = 4
}

resource "google_storage_bucket" "website" {
  name                        = "static-website-${random_id.bucket_suffix.hex}"
  location                    = "US-CENTRAL1"
  uniform_bucket_level_access = true

  # Delete the files along with the bucket. We have copies in website/.
  force_destroy = true
}
