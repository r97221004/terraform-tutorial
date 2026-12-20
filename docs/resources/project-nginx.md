# VPC and VM Project: Deploying NGINX

> Install NGINX with a startup script, open the page in a browser, and replace the VM without deleting the old one first.

---

[The last chapter](project-custom-firewall.md) ended with a VM that can be reached, but has nothing to answer with. Now it gets a web server.

Ubuntu's image doesn't include NGINX, so you give the VM a **startup script**: a shell script that Google Cloud runs as root every time the VM boots.

## Before you start

Continue in your `vpc-vm-project` directory, with the VM running. If you removed it, delete the `/*` and `*/` from `compute.tf`, and run `terraform apply`.

## Step 1: Write the startup script

Create `startup.sh`, next to your `.tf` files:

```bash
#!/bin/bash
# Installs NGINX. Google Cloud runs this as root every time the VM boots.
set -euo pipefail

# On a new VM, Ubuntu's automatic updates may be using apt. Wait up to 5 minutes.
apt-get -o DPkg::Lock::Timeout=300 update
apt-get -o DPkg::Lock::Timeout=300 install -y nginx
```

`set -euo pipefail` makes the script stop at the first error. Running it again does no harm: if NGINX is already installed, `apt-get` leaves it alone.

In `compute.tf`, add the script and a `depends_on`:

```hcl
resource "google_compute_instance" "web" {
  # name, machine_type, zone, tags, and labels stay as they are

  metadata_startup_script = file("${path.module}/startup.sh")

  # boot_disk and network_interface stay as they are

  # The startup script needs the internet, and nothing above mentions the route.
  depends_on = [google_compute_route.internet]
}
```

- **`file()`** reads a file into a string. `path.module` is the directory your `.tf` files are in.
- **`depends_on`** matters when you build everything from scratch. The script downloads NGINX, which needs the route to the internet. Nothing in the VM refers to that route, so Terraform might create the VM first. This is the [hidden dependency](resource-dependencies.md#explicit-dependencies-depends_on) `depends_on` is for.

Finally, let Terraform print the address, so you don't have to look it up with `gcloud`. Create `outputs.tf`:

```hcl
output "url" {
  description = "Where NGINX answers, once the startup script has finished."
  value       = "http://${google_compute_instance.web.network_interface[0].access_config[0].nat_ip}"
}
```

Terraform stores both `network_interface` and `access_config` as lists, even when there's only one. `[0]` takes the first.

## Step 2: Deploy it

```bash
terraform fmt
terraform apply
```

Read the plan before you type `yes`:

```text
  # google_compute_instance.web must be replaced
-/+ resource "google_compute_instance" "web" {
      + metadata_startup_script    = <<-EOT # forces replacement

Plan: 1 to add, 0 to change, 1 to destroy.
```

In the last chapter, the tag was added to the running VM. This time Terraform **replaces** it, and `-/+` gives the order: destroy first, then create.

```text
google_compute_instance.web: Destroying... [id=projects/tf-tutorial-3fa9c1/zones/us-central1-a/instances/nginx-web]
google_compute_instance.web: Destruction complete after 36s
google_compute_instance.web: Creating...
google_compute_instance.web: Creation complete after 26s [id=projects/tf-tutorial-3fa9c1/zones/us-central1-a/instances/nginx-web]

Apply complete! Resources: 1 added, 0 changed, 1 destroyed.

Outputs:

url = "http://203.0.113.10"
```

Open your own URL in a browser. It probably fails at first: the VM has been created, but it's still booting and installing NGINX. Wait one to three minutes, and reload:

> **Welcome to nginx!**

That's a web server, on a network of your own, built entirely with Terraform. 🎉

**If the page doesn't appear**, check two things:

- The address starts with `http://`. With `https://`, nothing answers.
- The script worked. Its messages are in the serial port output:

```bash
gcloud compute instances get-serial-port-output nginx-web \
  --zone="$TF_VAR_region-a" | grep startup-script
```

## Step 3: Create the new VM first

While Terraform was replacing the VM, there was no VM at all. With a real website, you'd want the new one to exist before the old one goes. That's [`create_before_destroy`](intro-meta-arguments.md#create_before_destroy-no-gap-while-replacing). Add it at the end of the VM:

```hcl
  # Keep the old VM until the new one exists.
  lifecycle {
    create_before_destroy = true
  }
```

To see it work, you need another change that replaces the VM. Give the website a page of its own, with one more line at the end of `startup.sh`:

```bash
echo "<h1>Hello from Terraform</h1>" > /var/www/html/index.html
```

```bash
terraform apply
```

The plan now shows `+/-`, create first. But the apply fails:

```text
google_compute_instance.web: Creating...

Error: Error creating instance: googleapi: Error 409: The resource
'projects/tf-tutorial-3fa9c1/zones/us-central1-a/instances/nginx-web' already exists, alreadyExists
```

For a moment there have to be two VMs, and two VMs in the same zone can't have the same name. Nothing is broken: the old VM wasn't touched, and still shows the welcome page.

So each new VM needs a new name. Let the script decide it: whenever the script changes, so does the name. The script is now used twice, so in `locals.tf`, make it a local, before the last `}`:

```hcl
  # Used twice: to set up the VM, and to name it.
  startup_script = file("${path.module}/startup.sh")
```

And in `compute.tf`, change these two lines:

```hcl
  name = "nginx-web-${substr(sha256(local.startup_script), 0, 6)}"

  metadata_startup_script = local.startup_script
```

`sha256()` turns any text into a long string of letters and digits, which is different for different text. `substr(…, 0, 6)` keeps the first six characters, enough for a name.

```bash
terraform fmt
terraform apply
```

```text
+/- resource "google_compute_instance" "web" {
      ~ name                       = "nginx-web" -> "nginx-web-da7c65" # forces replacement

google_compute_instance.web: Creating...
google_compute_instance.web: Creation complete after 23s [id=projects/tf-tutorial-3fa9c1/zones/us-central1-a/instances/nginx-web-da7c65]
google_compute_instance.web (deposed object d18da878): Destroying... [id=projects/tf-tutorial-3fa9c1/zones/us-central1-a/instances/nginx-web]
google_compute_instance.web: Destruction complete after 58s
```

This time the new VM comes first. The "deposed object" is the old one, waiting to be deleted. The new VM has a new external IP, so open the `url` from this apply, and after a few minutes you see **Hello from Terraform**.

The name follows only the script. If you change something else that replaces the VM, such as its image, you'd get the same 409 error, unless the script changes too.

## Is there still a gap?

Yes, but a shorter one. When we tried it, the website was down for roughly one and a half minutes, compared with about three and a half in the default order. Your times will differ, mostly because installing NGINX takes longer on some runs. Here's where the gap comes from:

```mermaid
---
config:
  look: handDrawn
  theme: default
  themeVariables:
    fontFamily: '"Comic Sans MS", "Comic Sans", "Segoe Print", "Bradley Hand", cursive'
    lineColor: '#64748B'
---
flowchart LR
    create["🆕 new VM created<br/>old page still works"]
    delete["🗑️ old VM deleted<br/>no page"]
    install["⏳ new VM still<br/>installing NGINX"]
    ready(["✅ new page works"])

    create ==> delete ==> install ==> ready

    classDef eng fill:#7B42BC,stroke:#4C1D95,stroke-width:3px,color:#FFFFFF
    classDef tgt fill:#0F172A,stroke:#16A34A,stroke-width:2px,color:#FFFFFF
    classDef bad fill:#0F172A,stroke:#DC2626,stroke-width:2px,color:#FFFFFF
    class create eng
    class delete,install bad
    class ready tgt
```

Terraform waits until the new VM **exists**, not until NGINX **answers**. As soon as the VM is created, it deletes the old one. And visitors would have to learn the new IP. Real websites solve both with several VMs behind a load balancer, which has one fixed address and sends visitors only to VMs that answer.

## Best practices

- **Keep the startup script in its own file**, and make it safe to run again, because it runs on every boot.
- **Don't keep anything important on the VM's disk.** Changing one line of the script replaces the VM, disk included.
- **With `create_before_destroy`, make sure the name can change**, or the new object can't be created next to the old one.
- **"Apply complete" doesn't mean the website works.** Open it and check.

## Clean up

If you're going straight on, keep everything: the next chapter reviews it all, then destroys it. For a break, remove everything:

```bash
terraform destroy
```

Commenting out `compute.tf`, as in the earlier chapters, no longer works by itself, because `outputs.tf` refers to the VM. When you come back, `terraform apply` builds the whole project again, website included.

---

[← VPC and VM Project: Creating Custom Firewall Rules](project-custom-firewall.md) · [↑ Contents](../../README.md) · [VPC and VM Project: Wrap-Up and Destroying Resources →](project-wrap-up.md)
