output "app_name" {
  value = "app-${random_id.suffix.hex}"
}

output "db_password" {
  value     = random_password.db.result
  sensitive = true
}
