resource "google_compute_network" "main" {
  name                    = "nginx-vpc"
  description             = "VPC and VM project. Managed by Terraform."
  auto_create_subnetworks = false
}

resource "google_compute_subnetwork" "public" {
  name          = "nginx-public"
  description   = "VMs reachable from the internet. Managed by Terraform."
  network       = google_compute_network.main.id
  region        = var.region
  ip_cidr_range = "10.0.0.0/24"
}
