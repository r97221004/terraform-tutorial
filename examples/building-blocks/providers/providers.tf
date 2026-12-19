# The default configuration: used by every google resource that doesn't
# say otherwise.
provider "google" {
  project = var.project_id
  region  = var.region
}

# A second configuration of the same provider, for another region.
# Resources use it only when they ask for it: provider = google.europe
provider "google" {
  alias   = "europe"
  project = var.project_id
  region  = "europe-west1"
}
