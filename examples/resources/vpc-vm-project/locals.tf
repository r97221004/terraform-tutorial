locals {
  common_labels = {
    project    = "nginx"
    managed-by = "terraform"
  }

  # The network tag that ties the firewall rule to the VM.
  web_tag = "web"
}
