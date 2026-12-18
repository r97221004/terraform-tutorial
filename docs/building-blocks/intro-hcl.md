# Introduction to HCL

> A tour of the HashiCorp Configuration Language: the kinds of block a Terraform configuration is made of, what each one is for, and how they refer to each other.

---

Every Terraform configuration is written in **HCL**, the HashiCorp Configuration Language. You've read some already: the network in [Exercise: Creating Infrastructure with Terraform](../iac-concepts/exercise-terraform.md) used four kinds of block. This chapter shows all the main kinds side by side, so you can recognize each one when you see it. It's a tour, not a deep dive: every block here is covered in a later chapter, and each section links to it.

[Anatomy of HCL](../getting-started/hcl-anatomy.md) in Part 1 covered the syntax itself, blocks, arguments, and expressions. Here the question is different: what are the blocks **for**?

## One file, or many

Terraform files end in `.tf`. The name before it doesn't matter: `main.tf`, `network.tf`, or `hcl.tf` all work the same way. Terraform reads every `.tf` file in the directory together, as one configuration, in no particular order. Teams split blocks into files by convention, which [Files and directories](../getting-started/hcl-anatomy.md#files-and-directories) describes.

The examples below all fit in one file, and they're in one: [`examples/building-blocks/intro-hcl/main.tf`](../../examples/building-blocks/intro-hcl/main.tf). Here's how its blocks connect:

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
    tf["⚙️ terraform<br/>which providers"]
    prov["🔌 provider<br/>how to reach GCP"]
    var["📥 variable<br/>input from outside"]
    loc["🧮 locals<br/>values computed inside"]
    res["🏗️ resource<br/>something Terraform manages"]
    data["🔍 data<br/>something it only reads"]
    out["📤 output<br/>a result, for the outside"]
    mod["📦 module<br/>a reusable group of blocks"]

    tf --> prov
    var -->|"var.…"| res
    var --> prov
    loc -->|"local.…"| res
    data -->|"data.….…"| res
    data --> out
    res -->|"….…"| out
    mod -.->|"module.….…"| out

    classDef ctrl fill:#0F172A,stroke:#2563EB,stroke-width:2px,color:#FFFFFF
    classDef eng fill:#7B42BC,stroke:#4C1D95,stroke-width:3px,color:#FFFFFF
    classDef tgt fill:#0F172A,stroke:#16A34A,stroke-width:2px,color:#FFFFFF
    class tf,prov ctrl
    class res,mod eng
    class var,loc,data,out tgt
```

## `terraform`: settings for the configuration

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

The `terraform` block configures Terraform itself for this configuration: which providers it needs and which versions, which Terraform versions it works with, and, as you'll see later in this part, where it stores its state. It has no labels, and a configuration usually has one. [Terraform Configuration](terraform-configuration.md) is next, and covers it in full.

## `provider`: how to reach a platform

```hcl
provider "google" {
  project = var.project_id
  region  = "us-central1"
}
```

A `provider` block configures one of the providers the `terraform` block asked for: here, which project and region the google provider works in by default. Its one label is the provider's name. [Terraform Providers](terraform-providers.md) covers it.

## `resource`: something Terraform manages

```hcl
resource "google_storage_bucket" "my_bucket" {
  name                        = var.bucket_name
  location                    = "US-CENTRAL1"
  uniform_bucket_level_access = true
  labels                      = local.bucket_labels
}
```

A `resource` block is something Terraform creates, changes, and deletes for you. It's the block you'll write most. It has two labels:

1. **The type**, `google_storage_bucket`: what kind of thing it is. The part before the first `_` usually names the provider that offers it, so this one comes from `google`. A VPC would be `google_compute_network`.
2. **The name**, `my_bucket`: how the rest of the configuration refers to it, as `google_storage_bucket.my_bucket`. It's only a name in your code; the bucket's name in Google Cloud is the `name` argument inside.

**The type and the name together must be unique.** Two buckets can't both be `my_bucket`. Paste a second copy of the bucket block at the end of [the example's `main.tf`](../../examples/building-blocks/intro-hcl/main.tf), run `terraform validate`, and Terraform refuses:

```text
Error: Duplicate resource "google_storage_bucket" configuration

  on main.tf line 63:
  63: resource "google_storage_bucket" "my_bucket" {

A google_storage_bucket resource named "my_bucket" was already declared at
main.tf:39,1-45. Resource names must be unique per type in each module.
```

A second bucket needs a different name, such as `my_other_bucket`. A `google_compute_network` named `my_bucket` would be allowed, because its type is different, though it would be a confusing name.

Inside the braces are **arguments**, each a name, `=`, and a value. Which arguments are allowed depends on the type: a bucket takes `location`, but a VPC doesn't. Paste this VPC at the end of the example instead, with a `location` it doesn't take:

```hcl
resource "google_compute_network" "my_network" {
  name     = "my-network"
  location = "US-CENTRAL1"
}
```

Terraform rejects it:

```text
Error: Unsupported argument

  on main.tf line 65, in resource "google_compute_network" "my_network":
  65:   location = "US-CENTRAL1"

An argument named "location" is not expected here.
```

Each type's page on the [Terraform Registry](../iac-concepts/terraform-architecture.md#tour-the-google-provider) lists its arguments. [Resources & Data Sources](../core-language/resources-and-data-sources.md) in Part 4 goes deeper.

## `data`: something Terraform only reads

```hcl
data "google_storage_bucket" "my_external_bucket" {
  name = "not-managed-by-us"
}
```

A `data` block, or **data source**, reads information about something that already exists, without managing it. It has the same two labels as a resource, and some types, like `google_storage_bucket`, exist both as a resource and as a data source. The difference is ownership:

| | `resource "google_storage_bucket"` | `data "google_storage_bucket"` |
|---|---|---|
| The bucket is | created and managed by this configuration | created and managed somewhere else: by hand, or by another team's configuration |
| Terraform | creates it, changes it, and deletes it | only reads it, on every plan |
| Referred to as | `google_storage_bucket.my_bucket` | `data.google_storage_bucket.my_external_bucket` |

A data source is how you use something you don't own, such as a network another team manages, without copying its details into your code. [Resources & Data Sources](../core-language/resources-and-data-sources.md#data-sources) covers them.

## `variable`: input from outside

```hcl
variable "bucket_name" {
  type        = string
  description = "Name of the bucket to create. Bucket names are global."
  default     = "my-default-bucket-name"
}
```

A `variable` block declares an **input**: a value you give the configuration when you run it, so the same code works in different places. Think of variables as a function's parameters. This one has:

- **a type**, `string`, so Terraform rejects anything else;
- **a description**, for whoever runs the configuration;
- **a default**, used when nobody sets a value. Without a default, the variable is required.

Use it anywhere as `var.bucket_name`, as the bucket above does, instead of writing the name into the code. You set it when you run Terraform, for example with `TF_VAR_bucket_name` or `-var="bucket_name=…"`. A good name says what the value is for: `bucket_name`, not `my_variable`.

## `output`: a result, for the outside

```hcl
output "bucket_url" {
  value = google_storage_bucket.my_bucket.url
}

output "external_bucket_location" {
  value = data.google_storage_bucket.my_external_bucket.location
}
```

An `output` block is the opposite of a variable: it exposes a value **from** the configuration. After an apply, Terraform prints outputs, and `terraform output` shows them again. Here, `url` is an attribute the bucket only has once it exists, so an output is how you find it without opening the Console. The second output shows that a value can come from a data source too; it can also come from a local, or even a variable.

## `locals`: values computed inside

```hcl
locals {
  bucket_labels = {
    managed-by = "terraform"
    team       = "data"
  }
}
```

A `locals` block defines **local values**: names for values you compute or reuse inside the configuration, which nobody sets from outside. If variables are a function's parameters, locals are the temporary variables inside its body. Here, `bucket_labels` is a set of labels written once and used by every bucket.

Notice the spelling: you define them in a `locals` block, plural, and use each one as `local.bucket_labels`, singular. One `locals` block can hold many values.

[Variables, Locals & Outputs](../core-language/variables-and-outputs.md) in Part 4 covers these three blocks.

## `module`: a reusable group of blocks

```hcl
module "my_module" {
  source = "./modules/example"
}
```

A `module` block uses a **module**: a directory of `.tf` files, packaged to be used again. `source` says where it is, here a folder next to this file; it can also be a module on the Terraform Registry or in a Git repository. The label, `my_module`, is how you refer to it, and to its outputs, as `module.my_module.…`. Modules are how teams avoid copying the same blocks between projects; Part 8 covers them, starting with [Writing Modules](../modules/writing-modules.md).

## How blocks refer to each other

Every block you can refer to has its own prefix:

| Block | Labels | Refer to it as |
|---|---|---|
| `terraform` | none | (not referred to) |
| `provider` | the provider's name | (used automatically by its resources) |
| `resource` | type, name | `google_storage_bucket.my_bucket.url` |
| `data` | type, name | `data.google_storage_bucket.my_external_bucket.url` |
| `variable` | name | `var.bucket_name` |
| `output` | name | (read from outside, with `terraform output`) |
| `locals` | none | `local.bucket_labels`, one per value |
| `module` | name | `module.my_module.<an output of the module>` |

These references are how blocks connect, and how Terraform works out the order to create things, as you saw in [the Terraform exercise](../iac-concepts/exercise-terraform.md#terraform-works-out-the-order).

## Check the example

You don't need a GCP project for this. `terraform validate` checks that every block is well formed and every reference points at something declared in the configuration, without contacting Google Cloud. Only `terraform init` goes online, to download the google provider:

```bash
cd examples/building-blocks/intro-hcl
terraform init
terraform validate
```

```text
Success! The configuration is valid.
```

Then try breaking it, and run `terraform validate` again each time: paste a second copy of the bucket block at the end of the file to get the `Duplicate resource` error above; paste the VPC block above at the end instead to get `Unsupported argument`; or change `var.bucket_name` to `var.bucket` to see what an undeclared reference looks like. Undo each change afterwards. Don't apply this example: the data source reads a bucket that doesn't exist, so `terraform plan` stops there. [Exercise: Our First Terraform Project](exercise-first-project.md) builds something you can apply.

## Best practices

- **Name things for what they are**: `bucket_name`, `model_weights`, not `my_variable` or `bucket1`.
- **Give every variable a type and a description.**
- **Use variables for what changes between uses**, and locals for values you compute or repeat inside.
- **Use a data source for what you don't own**, instead of copying its IDs into your code.
- **Split a growing configuration into files by topic**; Terraform reads them all as one.

---

[← Exercise: Exploring Terraform Stages](../iac-concepts/exercise-stages.md) · [↑ Contents](../../README.md) · [Terraform Configuration →](terraform-configuration.md)
