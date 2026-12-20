# VPC and VM Project: Launching the VM

> Pick an image, launch a VM in the subnet with an external IP, and find out why a VM that's "running" may not be.

---

The network is ready, so it's time for a server. In this chapter you launch a VM in the public subnet. It has an external IP but no web server yet, and nothing can reach it: the next chapters change that.

## Before you start

Continue in your `vpc-vm-project` directory. If you destroyed the network, the `terraform apply` below brings it back.

> 💸 **Cost.** This is the first thing in the project that can cost money. The `e2-micro` VM is covered by the [free tier](https://cloud.google.com/free/docs/free-cloud-features#compute), one per month in `us-central1`, `us-west1`, or `us-east1`. Its external IP isn't, and costs about $0.005 an hour. [Clean up](#clean-up) shows how to remove just the VM when you take a break.

## Step 1: Find an image

A VM's disk starts as a copy of an **image**, which holds the operating system. List the Ubuntu 24.04 ones:

```bash
gcloud compute images list --filter="family~ubuntu-2404" \
  --format="table(name,family,architecture)"
```

```text
NAME                               FAMILY                 ARCHITECTURE
ubuntu-2404-noble-amd64-v20261217  ubuntu-2404-lts-amd64  X86_64
ubuntu-2404-noble-arm64-v20261217  ubuntu-2404-lts-arm64  ARM64
```

- **The name** is one exact image, built on one day.
- **The family** always points to the newest image of its kind. Use the family, and every new VM starts up to date. Both work in every region.
- **The architecture** has to match the machine type's processor. An `e2-micro` is x86, so it needs the `amd64` one.

In Terraform, you write it as `project/family`. Canonical publishes the Ubuntu images in a project called `ubuntu-os-cloud`, so this one is `ubuntu-os-cloud/ubuntu-2404-lts-amd64`.

## Step 2: Write the VM

Create `compute.tf`:

```hcl
resource "google_compute_instance" "web" {
  name         = "nginx-web"
  machine_type = "e2-micro"
  zone         = "${var.region}-a"
  labels       = merge(local.common_labels, { role = "web-server" })

  boot_disk {
    initialize_params {
      image  = "ubuntu-os-cloud/ubuntu-2404-lts-amd64"
      size   = 10
      type   = "pd-standard"
      labels = local.common_labels
    }
  }

  network_interface {
    subnetwork = google_compute_subnetwork.public.id

    # An empty block is enough: it gives the VM an external IP.
    access_config {}
  }
}
```

- **`zone`**: a subnet covers a whole region, but a VM runs in one zone of it, here `us-central1-a`.
- **`labels`** adds the VM's own label to the common ones, as [the last chapter](project-common-labels.md#step-2-add-a-resources-own-labels) prepared.
- **`boot_disk`** is created from the image: 10 GB of standard disk, which the free tier also covers. It has `labels` of its own, because the VM's don't carry over. When the VM is deleted, this disk goes with it, so it can't stay behind and cost money.
- **`subnetwork`** puts the VM in your subnet, and makes Terraform create the subnet first.
- **`access_config {}`** is what gives the VM an **external IP**. Leave the block out, and the VM only has an internal one.

## Step 3: Launch it

```bash
terraform fmt
terraform apply
```

```text
google_compute_instance.web: Creating...
google_compute_instance.web: Creation complete after 28s [id=projects/tf-tutorial-3fa9c1/zones/us-central1-a/instances/nginx-web]
```

```bash
gcloud compute instances list
```

```text
NAME       ZONE           MACHINE_TYPE  PREEMPTIBLE  INTERNAL_IP  EXTERNAL_IP   STATUS
nginx-web  us-central1-a  e2-micro                   10.0.0.2     203.0.113.10  RUNNING
```

The internal IP comes from your subnet's range. The external IP is how the internet will find it; yours is different. Check the labels too:

```bash
gcloud compute instances describe nginx-web --zone="$TF_VAR_region-a" --format="yaml(labels)"
```

```text
labels:
  goog-terraform-provisioned: 'true'
  managed-by: terraform
  project: nginx
  role: web-server
```

The common labels and the VM's own, merged. The google provider adds the first one by itself.

Now try to reach the VM. This saves its external IP in a shell variable, then asks for a web page:

```bash
IP=$(gcloud compute instances describe nginx-web --zone="$TF_VAR_region-a" \
  --format="value(networkInterfaces[0].accessConfigs[0].natIP)")
curl --max-time 10 "http://$IP"
```

```text
curl: (28) Connection timed out after 10000 milliseconds
```

That's expected. No web server is running, and even if one were, the VPC's firewall lets nothing in. [The next chapter](project-understanding-firewall.md) explains how it decides.

## When "running" isn't running

What if you pick the wrong architecture? You'd expect an error. Here's what happens with the `arm64` image on the same `e2-micro`. You don't need to try it:

```text
google_compute_instance.web: Creation complete after 35s

Apply complete! Resources: 1 added, 0 changed, 0 destroyed.
```

```text
NAME       STATUS
nginx-web  RUNNING
```

Terraform reports success, and Google Cloud says `RUNNING`. But the VM never starts Ubuntu. What its screen would show is in the **serial port output**:

```bash
gcloud compute instances get-serial-port-output nginx-web --zone="$TF_VAR_region-a"
```

```text
Booting from Hard Disk 0...
Boot failed: not a bootable disk

No bootable device.
```

A healthy VM prints `Welcome to Ubuntu 24.04` there instead, followed by many lines about services starting.

`RUNNING` only means the virtual machine is switched on, not that the system inside it works, and it's billed either way. When a VM doesn't respond, the serial port output is the first place to look.

To fix it, you'd correct the image and apply again. The plan shows what that means:

```text
  # google_compute_instance.web must be replaced
              ~ image = "…/ubuntu-2404-noble-arm64-v20261217" -> "ubuntu-os-cloud/ubuntu-2404-lts-amd64" # forces replacement
```

A VM's image can't be changed in place, so Terraform deletes the VM and creates a new one. Anything stored on the old disk is lost.

## Best practices

- **Use an image family**, not an exact image name, so new VMs start with the latest updates.
- **Match the image's architecture to the machine type.** Nothing checks it for you.
- **Give a VM an external IP only if it needs one.** Each one costs money, and is one more thing exposed to the internet.
- **Check that the VM really works**, not just that it's `RUNNING`.

## Clean up

If you're going straight on to the next chapter, keep everything. If you're taking a break, remove the VM and keep the network, which is free. Put `/*` on the first line of `compute.tf` and `*/` on the last, which turns the whole file into a comment, and apply:

```bash
terraform apply
```

```text
  # google_compute_instance.web will be destroyed
  # (because google_compute_instance.web is not in configuration)

Plan: 0 to add, 0 to change, 1 to destroy.
```

Notice that this is `apply`, not `destroy`. Terraform makes Google Cloud match your code, and the code no longer has a VM. `terraform destroy` would remove the network as well. When you come back, delete the `/*` and `*/`, and apply again.

---

[← VPC and VM Project: Extracting Common Labels](project-common-labels.md) · [↑ Contents](../../README.md) · [VPC and VM Project: Understanding Firewall Rules →](project-understanding-firewall.md)
