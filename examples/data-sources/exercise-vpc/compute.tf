# This VM is ours. It goes into their subnet.
resource "google_compute_instance" "app" {
  name         = "app"
  machine_type = "e2-micro"
  zone         = "${var.region}-a"

  boot_disk {
    initialize_params {
      image = "ubuntu-os-cloud/ubuntu-2404-lts-amd64"
    }
  }

  network_interface {
    subnetwork = data.google_compute_subnetwork.prod.id
  }
}
