# Exercise: Fetching VPC Data

> Find a network that this configuration didn't create, and launch a VM in it.

---

In many companies, a platform team builds the networks, and everyone else puts their servers in them. [Introduction to Data Sources](intro-data-sources.md) played that through with a bucket. Now you do it with a real network.

## Before you start

You need the Compute Engine API, as in [the image exercise](exercise-image.md#before-you-start).

Then be the platform team, and create a VPC with one subnet by hand:

```bash
gcloud compute networks create prod-vpc --subnet-mode=custom \
  --description="Production network"
gcloud compute networks subnets create prod-subnet --network=prod-vpc \
  --region="$TF_VAR_region" --range=10.20.0.0/24
```

> 💸 **Cost.** The network is free. The `e2-micro` VM is covered by the [free tier](https://cloud.google.com/free/docs/free-cloud-features#compute), one per month in `us-central1`, `us-west1`, or `us-east1`, and has no external IP to pay for.

## Your task

From here on, you're yourself again, and may not change the network. Write a configuration that:

1. Finds the VPC `prod-vpc` and the subnet `prod-subnet`.
2. Outputs the VPC's `id`, the subnet's IP range, and the name of the VPC that the subnet is in.
3. Launches an `e2-micro` VM called `app` in that subnet, without an external IP.

You need two data sources:

- [`google_compute_network`](https://registry.terraform.io/providers/hashicorp/google/latest/docs/data-sources/compute_network)
- [`google_compute_subnetwork`](https://registry.terraform.io/providers/hashicorp/google/latest/docs/data-sources/compute_subnetwork)

Try it in a new directory before you read on. The solution is in [`examples/data-sources/exercise-vpc/`](../../examples/data-sources/exercise-vpc/).

## Step 1: Find the network

Use the same `versions.tf`, `providers.tf`, and `variables.tf` as in [the image exercise](exercise-image.md#step-1-find-the-image). Then, in `network.tf`:

```hcl
# The platform team manages these two. Terraform only reads them.
data "google_compute_network" "prod" {
  name = "prod-vpc"
}

data "google_compute_subnetwork" "prod" {
  name   = "prod-subnet"
  region = var.region
}
```

- **You find a VPC by its name.** On AWS, you'd often search by tag, but VPCs on Google Cloud don't have labels. A name is unique within a project, so it's enough.
- **A subnet also needs its region**, because another region can have a subnet with the same name.
- **If the network is in another project**, which is common in companies, add `project = "…"` to both.

And in `outputs.tf`:

```hcl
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
```

```bash
terraform init
terraform plan
```

```text
Changes to Outputs:
  + subnet_range = "10.20.0.0/24"
  + subnet_vpc   = "prod-vpc"
  + vpc_id       = "projects/tf-tutorial-3fa9c1/global/networks/prod-vpc"
```

You only wrote names. Terraform found the rest.

The two lookups know nothing about each other. If the subnet were in a different VPC, Terraform wouldn't complain, so `subnet_vpc` lets you see it. The subnet's `network` is a long address, and `basename()` keeps the part after the last `/`.

## Step 2: Launch a VM in it

In `compute.tf`:

```hcl
# This VM is ours. It goes into their subnet.
resource "google_compute_instance" "app" {
  name         = "app"
  machine_type = "e2-micro"
  zone         = "${var.region}-a"

  boot_disk {
    initialize_params {
      image = "ubuntu-os-cloud/ubuntu-2404-lts-amd64"
    }
  }

  network_interface {
    subnetwork = data.google_compute_subnetwork.prod.id
  }
}
```

The VM only needs the subnet, which already belongs to the VPC.

```bash
terraform fmt
terraform apply
```

```text
Plan: 1 to add, 0 to change, 0 to destroy.

google_compute_instance.app: Creation complete after 25s [id=projects/tf-tutorial-3fa9c1/zones/us-central1-a/instances/app]
```

One resource, not three: the network is only read. Check where the VM is:

```bash
gcloud compute instances list \
  --format="table(name,networkInterfaces[0].networkIP,networkInterfaces[0].network.basename())"
```

```text
NAME  NETWORK_IP  NETWORK
app   10.20.0.2   prod-vpc
```

Its IP comes from the platform team's range.

## When the name is wrong

Change `prod-vpc` to `prd-vpc`, and run a plan:

```text
Error: projects/tf-tutorial-3fa9c1/global/networks/prd-vpc not found

  with data.google_compute_network.prod,
  on network.tf line 2, in data "google_compute_network" "prod":
```

That's the **good** kind of mistake: Terraform stops before anything happens. Put the name back.

The bad kind is a wrong name that **exists**. Suppose there's also a `staging-subnet`, and you meant that one, but wrote `prod-subnet`. Terraform finds it, says nothing, and puts your test server in production. It can't know what you meant, so check the outputs before you type `yes`. You can also let Terraform check for you, with a [`postcondition`](../core-language/meta-arguments.md#precondition-and-postcondition-assumptions-checked), which Part 6 covers.

## Best practices

- **Look things up by name** instead of copying IDs and IP ranges into your code.
- **Output what you found**, and read it in the plan. A name that exists can still be the wrong one.
- **Tell the other team that you use their network.** They can't see it in their code.

## Clean up

First your VM:

```bash
terraform destroy
```

```text
Destroy complete! Resources: 1 destroyed.
```

The network is still there, because it was never yours. As the platform team, delete it by hand. The order matters: Google Cloud refuses to delete a subnet while a VM uses it, and a VPC while it has subnets.

```bash
gcloud compute networks subnets delete prod-subnet --region="$TF_VAR_region" --quiet
gcloud compute networks delete prod-vpc --quiet
```

---

[← Exercise: Fetching Project and Region Information](exercise-project-region.md) · [↑ Contents](../../README.md) · [Demo: Fetching Zones →](demo-zones.md)
