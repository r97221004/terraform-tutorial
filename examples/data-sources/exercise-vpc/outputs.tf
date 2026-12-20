output "vpc_id" {
  value = data.google_compute_network.prod.id
}

output "subnet_range" {
  value = data.google_compute_subnetwork.prod.ip_cidr_range
}

# The VPC that the subnet is really in. It should be the same one.
output "subnet_vpc" {
  value = basename(data.google_compute_subnetwork.prod.network)
}
