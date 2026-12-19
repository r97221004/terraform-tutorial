# VPC networks and subnets cost nothing on their own.
resource "google_compute_network" "main" {
  name                    = "providers-demo"
  auto_create_subnetworks = false
}

# No region and no provider argument: the default configuration, us-central1.
resource "google_compute_subnetwork" "us" {
  name          = "providers-demo-us"
  network       = google_compute_network.main.id
  ip_cidr_range = "10.0.1.0/24"
}

# Same resource type, but created through the aliased configuration,
# so it lands in europe-west1.
resource "google_compute_subnetwork" "europe" {
  provider = google.europe

  name          = "providers-demo-europe"
  network       = google_compute_network.main.id
  ip_cidr_range = "10.0.2.0/24"
}
