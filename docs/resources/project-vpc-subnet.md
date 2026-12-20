# VPC and VM Project: Launching the VPC and Subnet

> Set up the project's files, choose names that still make sense later, and create a VPC with one public subnet.

---

Everything in this project lives in a network, so the network comes first. This chapter sets up the configuration and creates two resources: a VPC, and a subnet in it. The later chapters add to the same files.

## Before you start

You need the Compute Engine API and the settings from the [Overview](project-overview.md#before-you-start). Then make a new, empty directory to work in:

```bash
mkdir vpc-vm-project
cd vpc-vm-project
```

The project's code is in [`examples/resources/vpc-vm-project/`](../../examples/resources/vpc-vm-project/), if you want to compare. It's the project as it stands at the end, so it also has what the later chapters add.

## Step 1: Set up the project

`versions.tf`:

```hcl
terraform {
  required_version = ">= 1.10"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 8.0"
    }
  }
}
```

`providers.tf`:

```hcl
provider "google" {
  project = var.project_id
  region  = var.region
}
```

`variables.tf`:

```hcl
variable "project_id" {
  type        = string
  description = "The GCP project to build in. Set via TF_VAR_project_id."
}

variable "region" {
  type        = string
  description = "Region for the subnet and the VM. Set via TF_VAR_region."
  default     = "us-central1"
}
```

This is the same setup as in [Exercise: Our First Terraform Project](../building-blocks/exercise-first-project.md). Download the provider:

```bash
terraform init
```

## Step 2: Create the VPC

The next chapters add more network resources, so give them a file of their own, `networking.tf`:

```hcl
resource "google_compute_network" "main" {
  name                    = "nginx-vpc"
  description             = "VPC and VM project. Managed by Terraform."
  auto_create_subnetworks = false
}
```

`auto_create_subnetworks = false` makes it a **custom mode** VPC, with only the subnets you create. Left out, you'd get a subnet in every region.

There's no IP range here. On Google Cloud, a VPC doesn't have one: each subnet has its own.

### Choosing names

This resource has two names. `nginx-vpc` is what Google Cloud and the Console show. `main` is what your code uses, in `google_compute_network.main`. You'll read that second name in every resource that refers to the VPC, so make it say something:

| Names | Good? |
|---|---|
| `main` | yes, when there's only one. Some teams use `this` instead; pick one and stick to it |
| `prod`, `staging` | yes, when there are several: each says which one it is |
| `vpc1`, `vpc2` | no. Everyone who reads `vpc2` has to look up what it is |

### Saying what it's for

In a project full of networks, how do you know where this one came from? Labels would be the usual answer, but [VPCs and subnets don't support them](intro-resources.md#some-arguments-are-common-but-not-universal). Two things do the job instead:

- **The `nginx-` prefix**, shared by every resource in this project, so they're easy to find together.
- **The `description`**, which says what it's for and that Terraform manages it, so nobody edits it by hand.

Get the description right the first time. Google Cloud can't change it on an existing VPC or subnet, so Terraform would replace the resource, and replacing the VPC takes everything in it along. Put nothing there that will go out of date.

## Step 3: Create the subnet

Below it, in the same file:

```hcl
resource "google_compute_subnetwork" "public" {
  name          = "nginx-public"
  description   = "VMs reachable from the internet. Managed by Terraform."
  network       = google_compute_network.main.id
  region        = var.region
  ip_cidr_range = "10.0.0.0/24"
}
```

- **`network`** refers to the VPC, so Terraform [creates the VPC first](resource-dependencies.md#implicit-dependencies-references).
- **`ip_cidr_range`** gives the subnet 256 addresses, from `10.0.0.0` to `10.0.0.255`. VMs in it get theirs from this range.
- **`public`** is named for its role. There's only one subnet now, but a private one would often come next, and then `main` would no longer say which is which.

Nothing in this block makes the subnet public. [On Google Cloud](../iac-concepts/exercise-manual.md#public-and-private-on-gcp) that depends on the VMs in it, and later chapters add what they need.

## Step 4: Apply it

```bash
terraform fmt
terraform validate
terraform plan
```

The important lines of the plan:

```text
  # google_compute_network.main will be created
  + resource "google_compute_network" "main" {
      + auto_create_subnetworks                   = false
      + id                                        = (known after apply)
      + name                                      = "nginx-vpc"
      ...
    }

  # google_compute_subnetwork.public will be created
  + resource "google_compute_subnetwork" "public" {
      + ip_cidr_range                    = "10.0.0.0/24"
      + name                             = "nginx-public"
      + network                          = (known after apply)
      + region                           = "us-central1"
      ...
    }

Plan: 2 to add, 0 to change, 0 to destroy.
```

The subnet's `network` is `(known after apply)` because the VPC has no ID until it exists. Create both:

```bash
terraform apply
```

```text
google_compute_network.main: Creating...
google_compute_network.main: Creation complete after 12s [id=projects/tf-tutorial-3fa9c1/global/networks/nginx-vpc]
google_compute_subnetwork.public: Creating...
google_compute_subnetwork.public: Creation complete after 15s [id=projects/tf-tutorial-3fa9c1/regions/us-central1/subnetworks/nginx-public]

Apply complete! Resources: 2 added, 0 changed, 0 destroyed.
```

One after the other, VPC first, as the reference requires.

## Step 5: Look at it in the Console

In the [Console](https://console.cloud.google.com/), search for **VPC networks** and open it. Your `nginx-vpc` is in the list, perhaps beside a network called `default`, which Google Cloud creates in new projects. Open `nginx-vpc`:

- **Subnets** shows `nginx-public`, with its region and range.
- **Firewalls** has no rules of yours yet, so nothing can connect from outside.
- **Routes** already has two entries, though you didn't create any. The next chapter looks at those.

Or use `gcloud`:

```bash
gcloud compute networks subnets list --filter="network~nginx-vpc"
```

The first columns:

```text
NAME          REGION       NETWORK    RANGE
nginx-public  us-central1  nginx-vpc  10.0.0.0/24
```

## Best practices

- **Name a resource in code for its role**, such as `main` or `public`, never `vpc1` and `vpc2`.
- **Give a project's resources a shared prefix**, and a `description` where there are no labels.
- **Split files by topic** as a project grows: `networking.tf` is easier to find your way around than one long `main.tf`.
- **Use custom mode VPCs.**

## Clean up

The next chapter continues from here. A VPC and a subnet cost nothing, so you can leave them. If you'd rather not, run `terraform destroy`, and `terraform apply` when you come back. Either way, keep the directory.

---

[← VPC and VM Project: Overview](project-overview.md) · [↑ Contents](../../README.md) · [VPC and VM Project: Routing to the Internet →](project-internet-route.md)
