# Exercise: Fetching Image Data

> Look up the newest image for a VM, instead of writing its name by hand.

---

Every VM starts from an image, such as `ubuntu-2404-noble-amd64-v20261217`. Canonical publishes a new one every few days. Write that name in your code, and it's soon out of date. In this exercise, a data source finds the newest one for you.

## Your task

1. Write a data source that finds the newest **Ubuntu 24.04** image for **x86** machines.
2. Output its name, and check it with `terraform plan`.
3. Launch an `e2-micro` VM that uses it.
4. Make sure the VM isn't replaced when a newer image comes out.

Some help:

- The data source is [`google_compute_image`](https://registry.terraform.io/providers/hashicorp/google/latest/docs/data-sources/compute_image). On the Registry, look for it under **Data Sources**. There's a *resource* with the same name, which creates an image of your own.
- [Launching the VM](../resources/project-vm.md#step-1-find-an-image) shows where Ubuntu's images are, and what a **family** is.
- Use `network = "default"`, the network that Google Cloud creates in new projects. The VM doesn't need an external IP.

Try it in a new directory before you read on. The solution is in [`examples/data-sources/exercise-image/`](../../examples/data-sources/exercise-image/).

## Before you start

You need the Compute Engine API. If you've done the VM project, it's already on, and running this again does no harm:

```bash
gcloud services enable compute.googleapis.com
```

> 💸 **Cost.** The `e2-micro` VM is covered by the [free tier](https://cloud.google.com/free/docs/free-cloud-features#compute), one per month in `us-central1`, `us-west1`, or `us-east1`. It has no external IP, so there's no charge for that. Destroy it when you're done.

## Step 1: Find the image

Set up `versions.tf`, `providers.tf`, and `variables.tf` as in [Launching the VPC and Subnet](../resources/project-vpc-subnet.md#step-1-set-up-the-project). Then, in `compute.tf`:

```hcl
# The newest Ubuntu 24.04 image for x86 machine types, published by Canonical.
data "google_compute_image" "ubuntu" {
  project = "ubuntu-os-cloud"
  family  = "ubuntu-2404-lts-amd64"
}
```

- **`project`** is where the image is published. Leave it out, and Terraform looks in your own project.
- **`family`** points to the newest image of its kind.

And in `outputs.tf`:

```hcl
output "image_name" {
  description = "The image that the family points to now."
  value       = data.google_compute_image.ubuntu.name
}
```

```bash
terraform init
terraform plan
```

```text
data.google_compute_image.ubuntu: Reading...
data.google_compute_image.ubuntu: Read complete after 4s [id=projects/ubuntu-os-cloud/global/images/ubuntu-2404-noble-amd64-v20261217]

Changes to Outputs:
  + image_name = "ubuntu-2404-noble-amd64-v20261217"
```

A plan is enough to see the answer: nothing has to be created. The name is only one of the attributes. Others are `creation_timestamp`, `disk_size_gb`, and `id`, which the VM needs.

## Step 2: Use it in a VM

Below the data source in `compute.tf`:

```hcl
resource "google_compute_instance" "web" {
  name         = "image-demo"
  machine_type = "e2-micro"
  zone         = "${var.region}-a"

  boot_disk {
    initialize_params {
      image = data.google_compute_image.ubuntu.id
    }
  }

  network_interface {
    network = "default"
  }
}
```

```bash
terraform fmt
terraform apply
```

```text
google_compute_instance.web: Creation complete after 24s [id=projects/tf-tutorial-3fa9c1/zones/us-central1-a/instances/image-demo]

Apply complete! Resources: 1 added, 0 changed, 0 destroyed.
```

An image isn't tied to a region on Google Cloud, so this works wherever the VM is. On AWS, every region has its own image IDs.

## Step 3: Protect the VM from newer images

A few days later, Canonical publishes a new image. You don't have to wait for it. This is what you'd see on your next plan, without having changed anything:

```text
  # google_compute_instance.web must be replaced
              ~ image = "…/ubuntu-2404-noble-amd64-v20261210" -> "…/ubuntu-2404-noble-amd64-v20261217" # forces replacement

Plan: 1 to add, 0 to change, 1 to destroy.
```

The data source found the new image, and a VM can't change its image in place. So Terraform would **delete your VM, with everything on its disk**, only because someone else published something.

Tell Terraform to leave the image alone once the VM exists. At the end of the VM:

```hcl
  # A newer image must not replace a running VM.
  lifecycle {
    ignore_changes = [boot_disk[0].initialize_params[0].image]
  }
```

`boot_disk` and `initialize_params` are blocks, which Terraform stores as lists, so `[0]` picks the first. Now a new image only changes the output. The VM stays as it is.

When you do want the newer image, ask for it:

```bash
terraform apply -replace=google_compute_instance.web
```

```text
  # google_compute_instance.web will be replaced, as requested
```

The new VM starts from the newest image. The difference is that **you** chose the moment.

## Do you need a data source for this?

Not always. The VM project wrote the family straight into the VM:

```hcl
image = "ubuntu-os-cloud/ubuntu-2404-lts-amd64"
```

That also starts from the newest image, and a later one doesn't replace the VM. For a single VM, it's simpler. Use the data source when you want to **know** which image it is: to see its name in the plan, to output it, or to use its other attributes.

## If there's no family

Not every image has a family. Then search by name with `filter`, where `*` stands for anything, and take the newest match:

```hcl
data "google_compute_image" "ubuntu" {
  project     = "ubuntu-os-cloud"
  filter      = "name = ubuntu-2404-noble-amd64-*"
  most_recent = true
}
```

Two things can go wrong, and the second is worse:

- **Without `most_recent`**, you get an error when several images match. Terraform won't choose for you.
- **With a pattern that's too loose**, there's no error at all, but you may get the wrong image. `ubuntu-2204-jammy-*` matches both x86 and arm64 images, and gave us an **arm64** one. On an `e2-micro`, that's a VM that's [`RUNNING`, but never boots](../resources/project-vm.md#when-running-isnt-running).

So write the pattern as exactly as you can, and look at what it finds before you use it.

## Best practices

- **Don't write exact image names in your code.** Use a family.
- **Look at what a data source finds**, with an output and a plan, before you build on it.
- **Remember that its answer can change.** Ask what happens to your resources when it does.

## Clean up

```bash
terraform destroy
```

---

[← Introduction to Data Sources](intro-data-sources.md) · [↑ Contents](../../README.md) · [Exercise: Fetching Project and Region Information →](exercise-project-region.md)
