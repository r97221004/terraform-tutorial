output "subnet_regions" {
  value = {
    us     = google_compute_subnetwork.us.region
    europe = google_compute_subnetwork.europe.region
  }
}
