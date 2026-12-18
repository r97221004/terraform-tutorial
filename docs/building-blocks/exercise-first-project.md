# Exercise: Our First Terraform Project

> Write a configuration from scratch: two providers, a random suffix, and a Cloud Storage bucket that uses it.

---

So far you've read configurations someone else wrote. This time you write one, file by file, using what the last two chapters covered: a `terraform` block with two providers, and resources that refer to each other. It creates a Cloud Storage bucket with a random suffix on its name.

This chapter writes the configuration and checks it without touching GCP. The next one, [Exercise: Exploring the Most Common CLI Commands](exercise-cli.md), runs it.

## Before you start

- Terraform installed ([Setup](../getting-started/setup.md)).
- A new, empty directory to work in, called `first-project`. The finished version is in [`examples/building-blocks/first-project/`](../../examples/building-blocks/first-project/) if you want to compare at the end.

You'll write five files:

| File | Holds |
|---|---|
| `versions.tf` | the `terraform` block: required Terraform and provider versions |
| `providers.tf` | the `provider "google"` block |
| `variables.tf` | the project ID and region |
| `main.tf` | the random suffix and the bucket |
| `outputs.tf` | the bucket's name, printed after an apply |

Terraform would read them the same way as one file, as [Introduction to HCL](intro-hcl.md#one-file-or-many) showed; the split is only for people. Some projects put the `terraform` block in `providers.tf` or `main.tf` instead of `versions.tf`. Any of these works, as long as a project is consistent.

## Step 1: Declare the providers

`versions.tf`:

```hcl
terraform {
  required_version = ">= 1.10"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 8.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.0"
    }
  }
}
```

This configuration needs two providers:

- **google**, any 8.x version, for the bucket.
- **random**, any 3.x version, for the suffix. The random provider generates random values: strings, numbers, IDs. It never contacts a cloud. It computes a value once, on the apply that creates it, and keeps it in Terraform's state, so later runs reuse it. Only replacing the resource, for example by changing its arguments, makes a new one.

As [Terraform Configuration](terraform-configuration.md#version-constraints) explained, `~> 8.0` means `>= 8.0, < 9.0` and `~> 3.0` means `>= 3.0, < 4.0`: new minor versions and fixes are fine, a new major version isn't.

## Step 2: Configure the google provider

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
  description = "The GCP project to create the bucket in."
}

variable "region" {
  type        = string
  description = "Default region for the google provider."
  default     = "us-central1"
}
```

The provider needs to know which project to work in. A project ID differs from person to person, so it's a variable with no default: Terraform asks for it when you run `plan` or `apply`, or reads it from `TF_VAR_project_id`. The region has a default, so you only set it if you want a different one. It's only the provider's default for resources that take a region, such as subnets or VMs; a bucket doesn't, so the bucket's own `location`, in Step 4, decides where it goes. Setting a default region anyway is common practice, so resources you add later have one. The random provider needs no configuration, so it has no `provider` block.

## Step 3: Create the random suffix

At the top of `main.tf`:

```hcl
# Bucket names are global across all of Google Cloud, so add a random suffix.
resource "random_id" "bucket_suffix" {
  byte_length = 6
}
```

Bucket names are global: no two buckets anywhere in Google Cloud can have the same name, and `example-bucket` is already taken. A random suffix makes the name unique without you picking one by hand.

A `random_id` generates `byte_length` random bytes, here 6, and offers them in several forms, as attributes:

| Attribute | Form | Length for 6 bytes |
|---|---|---|
| `hex` | hexadecimal, lowercase | 12 characters |
| `dec` | a decimal number | up to 15 digits |
| `b64_url` | base64, safe in URLs | 8 characters |
| `b64_std` | standard base64 | 8 characters |

`hex` suits a bucket name best: bucket names only allow lowercase letters, digits, dashes, underscores, and dots, and `hex` uses only digits and the letters `a` to `f`. The base64 forms mix in capital letters, which bucket names don't allow.

## Step 4: Create the bucket

Below it in `main.tf`:

```hcl
resource "google_storage_bucket" "example_bucket" {
  name                        = "example-bucket-${random_id.bucket_suffix.hex}"
  location                    = "US-CENTRAL1"
  uniform_bucket_level_access = true
}
```

- **`name`** is a string template. `${ … }` inserts the value of an expression into the string, here the suffix's `hex`, so the name ends up like `example-bucket-` followed by 12 hexadecimal characters. [String templates](../getting-started/hcl-anatomy.md#string-templates-and-heredocs) in Part 1 covers the syntax.
- **`location`** says where the bucket's data is stored. Every bucket needs one, and changing the provider's `region` doesn't change it.
- **`uniform_bucket_level_access`** controls access with IAM alone, rather than also with per-object permissions. It's the recommended setting, and many organizations require it.

The reference to `random_id.bucket_suffix` does more than build the name: it tells Terraform that the bucket depends on the suffix. Terraform creates the suffix first, then the bucket, without you saying so, just as it ordered the network in [the Terraform exercise](../iac-concepts/exercise-terraform.md#terraform-works-out-the-order).

## Step 5: Output the bucket's name

`outputs.tf`:

```hcl
output "bucket_name" {
  value = google_storage_bucket.example_bucket.name
}
```

The suffix is random, so you won't know the bucket's name until Terraform creates it. This output prints it at the end of the apply.

## Step 6: Check it

Download the providers and check the configuration:

```bash
terraform init
```

```text
Initializing provider plugins...
- Finding hashicorp/random versions matching "~> 3.0"...
- Finding hashicorp/google versions matching "~> 8.0"...
- Installing hashicorp/random v3.9.1...
- Installed hashicorp/random v3.9.1 (signed by HashiCorp)
- Installing hashicorp/google v8.12.0...
- Installed hashicorp/google v8.12.0 (signed by HashiCorp)

Terraform has created a lock file .terraform.lock.hcl to record the provider
selections it made above. Include this file in your version control repository
so that Terraform can guarantee to make the same selections by default when
you run "terraform init" in the future.
```

`init` downloads the newest google 8.x and random 3.x, and writes a lock file that records them. Your versions may be newer still. The example's lock file pins older ones, google 8.7.0 and random 3.9.1, so running `init` in the example directory installs those instead.

```bash
terraform fmt
terraform validate
```

```text
Success! The configuration is valid.
```

`terraform fmt` rewrites your files in the standard style and lists any it changed. `terraform validate` checks the configuration without contacting GCP: every block well formed, every reference declared. If it reports an error, compare your files with [the example](../../examples/building-blocks/first-project/).

Your configuration:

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
    var["📥 var.project_id<br/>var.region"]
    prov["🔌 provider google"]
    rprov["🔌 provider random"]
    rid["🎲 random_id.bucket_suffix<br/>computed locally, no cloud"]
    bkt["🪣 google_storage_bucket.example_bucket<br/>example-bucket-‹hex›"]
    out["📤 output bucket_name"]

    var --> prov
    prov -.->|"creates it in your project"| bkt
    rprov -.->|"generates it"| rid
    rid -->|".hex"| bkt
    bkt -->|".name"| out

    classDef ctrl fill:#0F172A,stroke:#2563EB,stroke-width:2px,color:#FFFFFF
    classDef eng fill:#7B42BC,stroke:#4C1D95,stroke-width:3px,color:#FFFFFF
    classDef tgt fill:#0F172A,stroke:#16A34A,stroke-width:2px,color:#FFFFFF
    class var,prov,rprov ctrl
    class rid,bkt eng
    class out tgt
```

Keep the directory: the next chapter runs `plan` and `apply` in it.

## Best practices

- **Declare every provider in `required_providers`**, including small ones like `random`.
- **Use a random suffix for names that must be globally unique**, such as buckets, instead of hoping a name is free.
- **Pick the form of a random value that fits where it goes**: `hex` for bucket names.
- **Use a variable for the project ID**, never a value written into the code, so the same configuration works in anyone's project.
- **Run `terraform fmt` and `terraform validate` before every plan.**

## Clean up

Nothing was created in GCP, so there's nothing to delete there. `init` downloaded the providers into `.terraform`; keep it, and the whole directory, for the next chapter.

---

[← Terraform Configuration](terraform-configuration.md) · [↑ Contents](../../README.md) · [Exercise: Exploring the Most Common CLI Commands →](exercise-cli.md)
