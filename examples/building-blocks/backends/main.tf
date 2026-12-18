resource "random_pet" "server" {}

output "server_name" {
  value = random_pet.server.id
}
