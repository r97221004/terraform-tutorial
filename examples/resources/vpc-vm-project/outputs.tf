output "url" {
  description = "Where NGINX answers, once the startup script has finished."
  value       = "http://${google_compute_instance.web.network_interface[0].access_config[0].nat_ip}"
}
