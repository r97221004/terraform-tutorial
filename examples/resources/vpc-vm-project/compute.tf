resource "google_compute_instance" "web" {
  name         = "nginx-web"
  machine_type = "e2-micro"
  zone         = "${var.region}-a"
  tags         = [local.web_tag]
  labels       = merge(local.common_labels, { role = "web-server" })

  boot_disk {
    initialize_params {
      image  = "ubuntu-os-cloud/ubuntu-2404-lts-amd64"
      size   = 10
      type   = "pd-standard"
      labels = local.common_labels
    }
  }

  network_interface {
    subnetwork = google_compute_subnetwork.public.id

    # An empty block is enough: it gives the VM an external IP.
    access_config {}
  }
}
