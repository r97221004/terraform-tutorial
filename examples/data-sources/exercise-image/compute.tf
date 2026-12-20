# The newest Ubuntu 24.04 image for x86 machine types, published by Canonical.
data "google_compute_image" "ubuntu" {
  project = "ubuntu-os-cloud"
  family  = "ubuntu-2404-lts-amd64"
}

resource "google_compute_instance" "web" {
  name         = "image-demo"
  machine_type = "e2-micro"
  zone         = "${var.region}-a"

  boot_disk {
    initialize_params {
      image = data.google_compute_image.ubuntu.id
    }
  }

  network_interface {
    network = "default"
  }

  # A newer image must not replace a running VM.
  lifecycle {
    ignore_changes = [boot_disk[0].initialize_params[0].image]
  }
}
