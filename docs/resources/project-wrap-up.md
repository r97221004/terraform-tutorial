# VPC and VM Project: Wrap-Up and Destroying Resources

> Review what you built, see what Terraform does when someone changes it by hand, then destroy it all with one command.

---

The website works, so the project is done. Two things are left: to see what happens when someone changes your VM without Terraform, and to clean up.

## Before you start

Continue in your `vpc-vm-project` directory, with everything running. If you destroyed it for a break, `terraform apply` brings it back.

## Step 1: See what you built

```bash
terraform state list
```

```text
google_compute_firewall.web
google_compute_instance.web
google_compute_network.main
google_compute_route.internet
google_compute_subnetwork.public
```

| Resource | What it does |
|---|---|
| `google_compute_network.main` | the VPC, a network of your own |
| `google_compute_subnetwork.public` | the IP range the VM lives in |
| `google_compute_route.internet` | the way out, for replies to visitors and for downloading NGINX |
| `google_compute_firewall.web` | the way in, for ports 80 and 443 |
| `google_compute_instance.web` | the VM, which installs NGINX by itself |

By hand, you'd have to create these five in the right order, remember every setting, and later find and delete each one. Terraform keeps track of all of them in its state.

## Step 2: Change something by hand

Suppose a colleague adds a network tag to your VM without telling you. Play the colleague. The VM's name ends in characters of its own, so look it up first:

```bash
VM=$(gcloud compute instances list --filter="name~^nginx-web" --format="value(name)")
gcloud compute instances add-tags "$VM" --zone="$TF_VAR_region-a" --tags=debug
```

Your code hasn't changed. Run a plan anyway:

```bash
terraform plan
```

```text
  # google_compute_instance.web will be updated in-place
  ~ resource "google_compute_instance" "web" {
      ~ tags                       = [
          - "debug",
            "web",
        ]
    }

Plan: 0 to add, 1 to change, 0 to destroy.
```

Before every plan, Terraform **refreshes**: it reads the real resources from Google Cloud, and compares them with your code. The code says the only tag is `web`, so Terraform wants to remove `debug`. A difference like this is called [drift](../building-blocks/terraform-state.md#refresh-and-drift).

**Labels are different.** If your colleague had added a label, such as `team=finance`, the plan would say `No changes`. The google provider only looks after the labels in your code, and leaves everyone else's alone.

## Step 3: Keep the change, or undo it

Now you decide who is right.

**To keep it**, the best way is to add the tag to your code. But sometimes another tool or team changes a setting all the time, and your code can't keep up. Then tell Terraform to leave it alone, with [`ignore_changes`](intro-meta-arguments.md#ignore_changes-leave-an-argument-alone). Try it, in the VM's `lifecycle` block:

```hcl
  lifecycle {
    create_before_destroy = true
    ignore_changes        = [tags]
  }
```

```bash
terraform plan
```

```text
No changes. Your infrastructure matches the configuration.
```

It has a price: Terraform now ignores **all** the VM's tags, yours included. If someone removed `web`, the website would go offline, and no plan would tell you.

**To undo it**, which is right here, take the `ignore_changes` line out again, and apply:

```bash
terraform apply
```

```text
google_compute_instance.web: Modifications complete after 20s

Apply complete! Resources: 0 added, 1 changed, 0 destroyed.
```

The `debug` tag is gone, and the VM matches your code again.

## Step 4: Destroy everything

```bash
terraform destroy
```

Read the plan. It should list your five resources, and nothing else:

```text
Plan: 0 to add, 0 to change, 5 to destroy.
```

Type `yes`. It takes a few minutes, most of them for the VM:

```text
google_compute_firewall.web: Destroying...
google_compute_instance.web: Destroying...
google_compute_firewall.web: Destruction complete after 13s
google_compute_instance.web: Destruction complete after 2m19s
google_compute_route.internet: Destroying...
google_compute_subnetwork.public: Destroying...
google_compute_route.internet: Destruction complete after 12s
google_compute_subnetwork.public: Destruction complete after 13s
google_compute_network.main: Destroying...
google_compute_network.main: Destruction complete after 24s

Destroy complete! Resources: 5 destroyed.
```

You never told Terraform this order. It's the order of creation, reversed: whatever uses something else goes first.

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
    vm["1️⃣ VM"]
    fw["1️⃣ firewall rule"]
    subnet["2️⃣ subnet"]
    route["2️⃣ route"]
    vpc["3️⃣ VPC"]

    vm ==> subnet ==> vpc
    vm ==> route ==> vpc
    fw ==> vpc

    classDef eng fill:#7B42BC,stroke:#4C1D95,stroke-width:3px,color:#FFFFFF
    class vm,fw,subnet,route,vpc eng
```

The route waits for the VM because of the `depends_on` you wrote in [the last chapter](project-nginx.md#step-1-write-the-startup-script).

`terraform destroy` is short for `terraform apply -destroy`. Both do the same.

## Step 5: Check that it's gone

```bash
terraform state list
```

It prints nothing: Terraform no longer manages anything here. Ask Google Cloud too:

```bash
gcloud compute instances list
gcloud compute networks list
```

`nginx-web` and `nginx-vpc` are in neither list. You may still see a network called `default`. Google Cloud creates one in new projects, and it isn't part of this one.

Your code is still here, though. Run `terraform apply` whenever you like, and a few minutes later the same website is back. Its IP may be different, so open the new `url`.

## What you learned

- **Build in small steps**, with a plan before each one.
- **References decide the order.** Use `depends_on` only for what a reference can't show.
- **Read the plan for `~` and `-/+`.** One updates the VM; the other deletes it and makes a new one.
- **Check from outside.** "Apply complete" and `RUNNING` don't mean the website works.
- **Make every change in the code.** What's changed by hand is undone by the next apply, or never noticed.

That's the end of Part 4, and your first complete project with Terraform. 🎉 Part 5 looks at the language itself in more depth, starting with providers.

---

[← VPC and VM Project: Deploying NGINX](project-nginx.md) · [↑ Contents](../../README.md) · [Providers & Version Pinning →](../core-language/providers.md)
