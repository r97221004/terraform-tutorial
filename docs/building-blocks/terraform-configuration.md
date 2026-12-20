# Terraform Configuration

> The `terraform` block: which Terraform and provider versions a configuration works with, where its state goes, and how version constraints are written.

---

[Introduction to HCL](intro-hcl.md) toured every kind of block, and [HCL Syntax](hcl-syntax.md) showed how they're written. This chapter takes the first one in depth: the `terraform` block, which configures Terraform itself rather than anything in Google Cloud. Here's a full one, with a backend added to show where it goes:

```hcl
terraform {
  required_version = ">= 1.10"

  backend "gcs" {
    bucket = "my-terraform-state"
  }

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 8.0"
    }
  }
}
```

It says three things: this configuration runs on Terraform 1.10 or newer, keeps its state in a Cloud Storage bucket, and needs the google provider, any 8.x version. The example for this chapter, [`examples/building-blocks/terraform-configuration/versions.tf`](../../examples/building-blocks/terraform-configuration/versions.tf), is the same block without the backend. By convention it lives in a file called `versions.tf`.

## What goes in it

| Setting | What it does |
|---|---|
| `required_version` | which versions of **Terraform itself** can run this configuration |
| `required_providers` | which **providers** it needs, where to download them, and which of their versions |
| `backend` | where Terraform keeps the [state](terraform-state.md) for this configuration |
| `cloud` | connects the configuration to HCP Terraform instead of a backend |

All four are optional. Without `required_version` any Terraform runs it; without `required_providers` Terraform guesses providers from resource names; without a backend or a cloud block, state goes to a local `terraform.tfstate` file. The examples in this tutorial always set the first two, and a backend comes later in this part.

`required_version` and `required_providers` are easy to mix up. `required_version` is about the `terraform` binary you run; each provider's version goes inside `required_providers`. Changing one never affects the other.

## Only constants are allowed

Everything in the `terraform` block must be written out literally. Variables, locals, and references to resources are all refused:

```hcl
terraform {
  backend "gcs" {
    bucket = var.bucket
  }
}
```

```text
Error: Variables not allowed

  on main.tf line 3, in terraform:
   3:     bucket = var.bucket

Variables may not be used here.
```

The reason is timing. `terraform init` reads this block **first**, before anything else in the configuration is evaluated:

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
    init["⚙️ terraform init<br/>reads the terraform block"]
    ver["✅ required_version<br/>is this binary allowed?"]
    back["🗄️ backend<br/>connect to the state"]
    prov["🔌 required_providers<br/>download the providers"]
    rest["🏗️ everything else<br/>variables, resources, …<br/>evaluated by plan and apply"]

    init --> ver --> back --> prov --> rest

    classDef ctrl fill:#0F172A,stroke:#2563EB,stroke-width:2px,color:#FFFFFF
    classDef eng fill:#7B42BC,stroke:#4C1D95,stroke-width:3px,color:#FFFFFF
    classDef tgt fill:#0F172A,stroke:#16A34A,stroke-width:2px,color:#FFFFFF
    class init ctrl
    class ver,back,prov eng
    class rest tgt
```

These settings decide how Terraform starts up: which binary may run, where the state is, and which providers to install. They're settled before Terraform begins working on variables, resources, or anything else in the configuration, so they can't depend on any of it. When a backend setting really must differ, such as one bucket per environment, Terraform lets you pass it on the command line instead; [Exercise: Partial Backend Configuration](exercise-partial-backend.md) shows how.

## `required_version`: which Terraform

```hcl
required_version = ">= 1.10"
```

If the `terraform` binary doesn't match, most commands, including `init`, `validate`, `plan`, and `apply`, stop before doing anything. With `"~> 1.5.0"`, Terraform 1.17.3 refuses:

```text
Error: Unsupported Terraform Core version

  on versions.tf line 6, in terraform:
   6:   required_version = "~> 1.5.0"

This configuration does not support Terraform version 1.17.3. To proceed,
either choose another supported Terraform version or update this version
constraint. Version constraints are normally set for good reason, so updating
the constraint may lead to other errors or unexpected behavior.
```

This is a safety net. Newer configurations use features older binaries don't have, and a teammate on an old version gets this clear error instead of a confusing one halfway through. Run `terraform version` to see which version you have. This tutorial's examples ask for `>= 1.10`, a minimum with no upper limit, so any newer Terraform works.

## `required_providers`: which providers

```hcl
required_providers {
  google = {
    source  = "hashicorp/google"
    version = "~> 8.0"
  }
}
```

Each entry names a provider (`google`), says where to download it (`hashicorp/google`, on the Terraform Registry), and which of its versions are acceptable. The first `terraform init` picks the newest version that matches and records it in the **lock file**, `.terraform.lock.hcl`. After that, `init` reuses the locked version instead of looking for a newer one, so everyone gets the same provider. The example comes with a lock file that holds 8.7.0:

```text
Initializing provider plugins...
- Reusing version 8.7.0 of hashicorp/google from the dependency lock file
- Installing hashicorp/google v8.7.0...
- Installed hashicorp/google v8.7.0 (signed by HashiCorp)
```

A constraint no version satisfies fails here. Change `"~> 8.0"` to `"~> 99.0"` and `init` points out that the locked 8.7.0 doesn't match:

```text
Error: Failed to query available provider packages

Could not retrieve the list of available versions for provider
hashicorp/google: locked provider registry.terraform.io/hashicorp/google
8.7.0 does not match configured version constraint ~> 99.0; must use
terraform init -upgrade to allow selection of new versions
```

`terraform init -upgrade` lets it choose again, and then it fails for the real reason: `no available releases match the given constraints ~> 99.0`. [Terraform Providers](terraform-providers.md) covers providers in this part, and [Providers & Version Pinning](../core-language/providers.md) in Part 6 covers the lock file in depth.

## `backend`: where state goes

```hcl
backend "gcs" {
  bucket = "my-terraform-state"
}
```

Terraform remembers what it created in a **state** file. By default that's `terraform.tfstate` in the current directory, which is fine for one person and a problem for a team. A `backend` block stores it somewhere shared instead; its label says which kind, here `gcs`, Cloud Storage. [Terraform State](terraform-state.md) and [Backends in Terraform](backends.md) explain why, and [Exercise: Setting Up a Remote GCS Backend](exercise-gcs-backend.md) sets one up.

## `cloud`: HCP Terraform

A `cloud` block connects the configuration to **HCP Terraform**, HashiCorp's hosted service, formerly called Terraform Cloud. HCP Terraform stores state and by default runs `plan` and `apply` on its own machines. A configuration uses either a `cloud` block or a `backend` block, never both:

```text
Error: Conflicting 'cloud' and 'backend' configuration blocks are present
```

This tutorial keeps state in Cloud Storage with a `backend`, so it doesn't use `cloud`.

## Version constraints

`required_version` and the `version` of each provider use the same syntax: a string of one or more conditions, joined by commas. A version must satisfy **all** of them.

| Operator | Means | Example |
|---|---|---|
| `=`, or no operator | exactly this version | `"= 1.17.3"`, `"1.17.3"` |
| `!=` | anything except this version | `"!= 8.3.0"` |
| `>`, `>=`, `<`, `<=` | the comparison is true | `">= 1.10"` |
| `~>` | only the rightmost number given may increase | `"~> 8.0"` |

Two of these need a closer look.

**A version with no operator means exactly that version**, not "at least". `required_version = "1.7.0"` refuses 1.7.1.

**`~>`, the pessimistic operator, fixes every number except the last one you write**, which can only go up:

- `~> 5.33.0` allows 5.33.0, 5.33.1, … 5.33.10, but not 5.34.0. It means `>= 5.33.0, < 5.34.0`.
- `~> 5.33` allows 5.33, 5.34, … any 5.x from 5.33, but not 6.0. It means `>= 5.33, < 6.0`.

So the number of digits matters: `~> 1.5` allows 1.17, but `~> 1.5.0` doesn't. Note that `~> 1.5` doesn't mean "any 1.x" either: 1.4 is below its minimum.

`!=` is for skipping one bad release. If version 8.3.0 of a provider has a bug that affects you, `">= 8.0, != 8.3.0"` keeps everything else.

Here's how some constraints treat Terraform 1.17.3, checked by running `terraform init` with each:

| `required_version` | Allows | 1.17.3? |
|---|---|---|
| `">= 1.7.0"` | 1.7.0 and anything newer | ✅ |
| `"> 1.5.0, < 1.7.0"` | above 1.5.0 and below 1.7.0: 1.5.1 up to the last 1.6.x | ❌ |
| `"~> 1.5.0"` | 1.5.x only | ❌ |
| `"~> 1.5"` | 1.5 up to the last 1.x | ✅ |
| `"!= 1.17.3"` | anything except 1.17.3 | ❌ |

## Try it

The example needs no GCP project; `terraform init` only downloads the google provider:

```bash
cd examples/building-blocks/terraform-configuration
terraform init
```

Then edit [`versions.tf`](../../examples/building-blocks/terraform-configuration/versions.tf) and run `terraform init` again after each change:

1. Change `required_version` to `"~> 1.5.0"`, or any constraint your version doesn't match, to get `Unsupported Terraform Core version`.
2. Change the google provider's `version` to `"~> 99.0"` to see the lock file refuse it, then run `terraform init -upgrade` to see that no such version exists.

Undo both changes when you're done, so `init` succeeds again.

## Best practices

- **Always set `required_version` and `required_providers`.** They are the one place a reader sees what the configuration depends on.
- **Use `~> <major>.<minor>` for providers** in a configuration you apply, such as `~> 8.0`: you get fixes and features, never a new major version that can break you.
- **Use a minimum, `>= …`, for Terraform itself**, and raise it when you start using a newer feature.
- **Commit the lock file**, so everyone gets the same provider versions.
- **Keep the `terraform` block in `versions.tf`**, where people expect it.

## Clean up

Nothing to delete in GCP. To remove the downloaded provider, run this in the example's directory:

```bash
rm -rf .terraform
```

---

[← HCL Syntax](hcl-syntax.md) · [↑ Contents](../../README.md) · [Exercise: Our First Terraform Project →](exercise-first-project.md)
