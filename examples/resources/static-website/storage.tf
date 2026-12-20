# Bucket names are global across all of Google Cloud, so add a random suffix.
resource "random_id" "bucket_suffix" {
  byte_length = 4
}

resource "google_storage_bucket" "website" {
  name                        = "static-website-${random_id.bucket_suffix.hex}"
  location                    = "US-CENTRAL1"
  uniform_bucket_level_access = true
  public_access_prevention    = "inherited"

  # Delete the files along with the bucket. We have copies in website/.
  force_destroy = true

  website {
    main_page_suffix = "index.html"
    not_found_page   = "error.html"
  }
}

# Anyone on the internet can read the files, but not list, change, or delete them.
resource "google_storage_bucket_iam_member" "public_read" {
  bucket = google_storage_bucket.website.name
  role   = "roles/storage.legacyObjectReader"
  member = "allUsers"
}

# no-cache: check for a new version on every visit, so updates show right away.
resource "google_storage_bucket_object" "index" {
  bucket        = google_storage_bucket.website.name
  name          = "index.html"
  source        = "${path.module}/website/index.html"
  content_type  = "text/html"
  cache_control = "no-cache"
}

resource "google_storage_bucket_object" "error" {
  bucket        = google_storage_bucket.website.name
  name          = "error.html"
  source        = "${path.module}/website/error.html"
  content_type  = "text/html"
  cache_control = "no-cache"
}
