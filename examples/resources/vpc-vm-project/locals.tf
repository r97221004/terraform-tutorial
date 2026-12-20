locals {
  common_labels = {
    project    = "nginx"
    managed-by = "terraform"
  }

  # The network tag that ties the firewall rule to the VM.
  web_tag = "web"

  # Used twice: to set up the VM, and to name it.
  startup_script = file("${path.module}/startup.sh")
}
