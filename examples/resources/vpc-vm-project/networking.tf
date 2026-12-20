resource "google_compute_network" "main" {
  name                            = "nginx-vpc"
  description                     = "VPC and VM project. Managed by Terraform."
  auto_create_subnetworks         = false
  delete_default_routes_on_create = true
}

resource "google_compute_subnetwork" "public" {
  name          = "nginx-public"
  description   = "VMs reachable from the internet. Managed by Terraform."
  network       = google_compute_network.main.id
  region        = var.region
  ip_cidr_range = "10.0.0.0/24"
}

resource "google_compute_route" "internet" {
  name             = "nginx-internet"
  description      = "Sends traffic for the internet out. Managed by Terraform."
  network          = google_compute_network.main.id
  dest_range       = "0.0.0.0/0"
  next_hop_gateway = "default-internet-gateway"
}

resource "google_compute_firewall" "web" {
  name          = "nginx-allow-web"
  description   = "HTTP and HTTPS from anywhere to web servers. Managed by Terraform."
  network       = google_compute_network.main.id
  source_ranges = ["0.0.0.0/0"]
  target_tags   = [local.web_tag]

  allow {
    protocol = "tcp"
    ports    = ["80", "443"]
  }
}
