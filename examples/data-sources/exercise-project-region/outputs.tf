output "user" {
  value = data.google_client_openid_userinfo.current.email
}

output "project_name" {
  value = data.google_project.current.name
}

output "project_number" {
  value = data.google_project.current.number
}

output "region" {
  value = data.google_client_config.current.region
}

output "compute_service_account" {
  description = "The service account that VMs created in the Console use by default."
  value       = "${data.google_project.current.number}-compute@developer.gserviceaccount.com"
}
