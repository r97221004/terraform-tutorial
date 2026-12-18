# The network from "Exercise: Creating Infrastructure Manually", as code:
# one custom-mode VPC, a public and a private subnet, and Cloud NAT for the
# private subnet only. Everything is in one file so you can read it top to
# bottom; later chapters split configurations into several files.

# Which Terraform and which provider this configuration needs.
terraform {
  required_version = ">= 1.10"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 8.0"
    }
  }
}

# Where the google provider creates things.
provider "google" {
  project = var.project_id
  region  = var.region
}

variable "project_id" {
  description = "The GCP project to create the network in. Set via TF_VAR_project_id."
  type        = string
}

variable "region" {
  description = "Region for both subnets, the Cloud Router, and Cloud NAT."
  type        = string
  default     = "us-central1"
}

# The VPC. Custom mode: no subnets are created for you.
resource "google_compute_network" "demo_vpc" {
  name                    = "demo-vpc"
  auto_create_subnetworks = false
}

# Public by convention: VMs here may get an external IP.
resource "google_compute_subnetwork" "public_subnet" {
  name          = "public-subnet"
  region        = var.region
  network       = google_compute_network.demo_vpc.id
  ip_cidr_range = "10.0.0.0/24"
}

# Private by convention: VMs here get no external IP. They reach Google APIs
# through Private Google Access and the internet through Cloud NAT.
resource "google_compute_subnetwork" "private_subnet" {
  name                     = "private-subnet"
  region                   = var.region
  network                  = google_compute_network.demo_vpc.id
  ip_cidr_range            = "10.0.1.0/24"
  private_ip_google_access = true
}

# Cloud NAT runs on a Cloud Router.
resource "google_compute_router" "demo_router" {
  name    = "demo-router"
  region  = var.region
  network = google_compute_network.demo_vpc.id
}

# Outbound internet for the private subnet only. Nothing can connect in.
resource "google_compute_router_nat" "demo_nat" {
  name   = "demo-nat"
  region = var.region
  router = google_compute_router.demo_router.name

  nat_ip_allocate_option             = "AUTO_ONLY"
  source_subnetwork_ip_ranges_to_nat = "LIST_OF_SUBNETWORKS"

  subnetwork {
    name                    = google_compute_subnetwork.private_subnet.id
    source_ip_ranges_to_nat = ["ALL_IP_RANGES"]
  }
}
