# The platform team manages these two. Terraform only reads them.
data "google_compute_network" "prod" {
  name = "prod-vpc"
}

data "google_compute_subnetwork" "prod" {
  name   = "prod-subnet"
  region = var.region
}
