# Introduction to Resources

> What resources are, why each type takes different arguments, how Terraform ties a block to a real object, and the resources that never leave your machine.

---

**Resources are the main building blocks of Terraform.** Each `resource` block describes one object you want Terraform to manage: a virtual network, a VM, a DNS record, a disk. Most of any configuration is resource blocks; the other blocks are there to support them.

You've already written a few, in [Exercise: Our First Terraform Project](../building-blocks/exercise-first-project.md). This chapter covers the rules they all share. The rest of Part 4 puts them to work: how resources depend on each other, and then two projects, a network with a web server and a website served from a bucket.

## Before you start

```bash
cd examples/resources/intro-resources
terraform init
```

You'll only check this example with `terraform validate`, not apply it, so nothing is created and nothing costs money.

## Three resources

From [`main.tf`](../../examples/resources/intro-resources/main.tf):

```hcl
resource "google_compute_instance" "web" {
  name         = "web"
  machine_type = "e2-micro"
  zone         = "us-central1-a"

  boot_disk {
    initialize_params {
      image = "ubuntu-os-cloud/ubuntu-2404-lts-amd64"
    }
  }

  network_interface {
    network = "default"
  }
}

resource "google_storage_bucket" "assets" {
  name     = "web-assets-${random_id.suffix.hex}"
  location = "US-CENTRAL1"
}

resource "random_id" "suffix" {
  byte_length = 4
}
```

A VM, a bucket, and a random value. They're very different things, but every block has the same shape: the word `resource`, a **type**, a **name**, and a body of arguments.

## The type decides the arguments

A VM needs a `machine_type`. A bucket has no use for one, and a `random_id` needs neither a `machine_type` nor a `location`. Each resource type has its own list of arguments, some required and some optional.

Terraform checks your code against that list. An argument the type doesn't have is an [`Unsupported argument` error](../building-blocks/intro-hcl.md#resource-something-terraform-manages), as you saw in Part 3. Leaving out a required one is an error too. Delete the `machine_type` line from the VM, and check:

```bash
terraform validate
```

```text
Error: Missing required argument

  on main.tf line 1, in resource "google_compute_instance" "web":
   1: resource "google_compute_instance" "web" {

The argument "machine_type" is required, but no definition was found.
```

Both mistakes are caught before anything is created. Put the line back with `git checkout main.tf`.

### Some arguments are common, but not universal

Within one provider, many types share an argument. In the google provider, the usual example is `labels`: key-value pairs for finding resources and splitting up the bill. It's written the same way wherever it's supported:

```hcl
labels = {
  team = "web"
}
```

But not every type supports it:

| Resource | `labels`? |
|---|---|
| VM, disk, bucket | yes |
| VPC, subnet, firewall rule | no |

Other providers have their own conventions: AWS calls the same idea `tags`. Google Cloud VMs have a `tags` argument too, but it means something else: **network tags**, which firewall rules use to pick VMs. When in doubt, check the type's page on the [Terraform Registry](../iac-concepts/terraform-architecture.md#tour-the-google-provider).

## The address ties a block to a real object

The type and the name together form the resource's **address**, such as `google_storage_bucket.assets`. Terraform's state records which real object belongs to each address:

```mermaid
---
config:
  look: handDrawn
  theme: default
  themeVariables:
    fontFamily: '"Comic Sans MS", "Comic Sans", "Segoe Print", "Bradley Hand", cursive'
    lineColor: '#64748B'
    edgeLabelBackground: '#475569'
  themeCSS: |
    .edgeLabel, .edgeLabel p, .edgeLabel span { color: #FFFFFF !important; }
---
flowchart LR
    code["📝 your code<br/>resource #quot;google_storage_bucket#quot; #quot;assets#quot;"]
    state[("📄 state<br/>google_storage_bucket.assets<br/>→ web-assets-1b7f3c8d")]
    real["🪣 Google Cloud<br/>bucket web-assets-1b7f3c8d"]

    code -->|"address"| state
    state -->|"real object"| real

    classDef ctrl fill:#0F172A,stroke:#2563EB,stroke-width:2px,color:#FFFFFF
    classDef eng fill:#7B42BC,stroke:#4C1D95,stroke-width:3px,color:#FFFFFF
    classDef tgt fill:#0F172A,stroke:#16A34A,stroke-width:2px,color:#FFFFFF
    class code ctrl
    class state eng
    class real tgt
```

That's why **an address must be unique within a module**. If two blocks were both `google_storage_bucket.assets`, Terraform couldn't tell which one the bucket belongs to, so it stops with a [`Duplicate resource` error](../building-blocks/intro-hcl.md#resource-something-terraform-manages). Two buckets named `assets` and `logs` are fine, and so are a bucket and a VM that are both named `web`.

## Which provider creates it

Unless you say otherwise, a resource uses its provider's **default configuration**: the `provider` block without an `alias`. To use another one, set the `provider` argument:

```hcl
provider = google.europe
```

You did this in [Exercise: Working with Providers](../building-blocks/exercise-providers.md#2-two-configurations-of-one-provider), to create a bucket in another region.

## Some resources are local only

Not every resource is something in the cloud. A few only compute a value on your machine and keep it in state, for other resources to use:

| Resource | What it generates |
|---|---|
| `random_id`, `random_pet`, `random_password` | random values, such as a suffix for a bucket name |
| `tls_private_key` | a private key |
| `tls_self_signed_cert` | a self-signed TLS certificate, for testing |

They work like any other resource: they appear in the plan, they're recorded in state, and `terraform destroy` removes them. Creating one needs no cloud account and costs nothing.

> ⚠️ **State holds their values in plain text**, including passwords and private keys. Use a generated key for a lab, not for production.

## One block, many objects

A block normally creates one object. With `count` or `for_each`, the same block creates several, such as three VMs or a bucket per team, without copying it. [Introduction to Meta-Arguments](intro-meta-arguments.md) introduces both, and [Meta-Arguments](../core-language/meta-arguments.md) in Part 6 covers them in depth.

## Best practices

- **Name a resource for its role**, such as `assets` or `web`, not its type. `google_storage_bucket.assets_bucket` says "bucket" twice.
- **Keep the type's Registry page open** while you write a resource, for its required and optional arguments.
- **Run `terraform validate` after adding a resource.** It catches wrong and missing arguments in seconds.

## Clean up

Nothing was created, so there's nothing to destroy. To remove the downloaded providers:

```bash
rm -rf .terraform
```

---

[← Exercise: Working with Providers](../building-blocks/exercise-providers.md) · [↑ Contents](../../README.md) · [Resource Dependencies →](resource-dependencies.md)
