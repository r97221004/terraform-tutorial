resource "google_compute_instance" "web" {
  name         = "web"
  machine_type = "e2-micro"
  zone         = "us-central1-a"

  boot_disk {
    initialize_params {
      image = "ubuntu-os-cloud/ubuntu-2404-lts-amd64"
    }
  }

  network_interface {
    network = "default"
  }
}

resource "google_storage_bucket" "assets" {
  name     = "web-assets-${random_id.suffix.hex}"
  location = "US-CENTRAL1"
}

resource "random_id" "suffix" {
  byte_length = 4
}
