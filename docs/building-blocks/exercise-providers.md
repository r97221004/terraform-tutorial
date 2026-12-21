# Exercise: Working with Providers

> Why the provider's local name matters, two configurations of one provider with `alias`, and which provider version is really installed.

---

[Terraform Providers](terraform-providers.md) covered the rules. This exercise tries three of them out: naming a provider, configuring it twice, and changing its version.

## Before you start

You need the settings from [Setting Up Google Cloud](../getting-started/gcp-setup.md#6-save-your-settings). This exercise creates a VPC network with two subnets, which cost nothing, but it needs the Compute Engine API:

```bash
gcloud services enable compute.googleapis.com
```

The code is in [`examples/building-blocks/providers/`](../../examples/building-blocks/providers/).

## 1. The local name

In `required_providers`, the key in front of each provider is its **local name**: what the provider is called inside this configuration. Every example so far used `google` for `hashicorp/google`. Does it have to be?

Here's what happens with another name. You don't need to run this; the example already uses the right one. Suppose the provider is declared as `whatever`, and configured under that name:

```hcl
terraform {
  required_providers {
    whatever = {
      source  = "hashicorp/google"
      version = "~> 8.0"
    }
  }
}

provider "whatever" {
  project = var.project_id
  region  = "us-central1"
}

resource "google_compute_network" "main" {
  name                    = "providers-demo"
  auto_create_subnetworks = false
}
```

`init` and `plan` both work, but both warn:

```text
Warning: Duplicate required provider

Provider "registry.terraform.io/hashicorp/google" was implicitly required via
resource "google_compute_network.main", but listed in required_providers as
"whatever". Either the local name in required_providers must match the
resource name, or the "whatever" provider must be assigned within the
resource block.
```

Terraform finds a resource's provider by the prefix of its type: `google_compute_network` asks for a provider called `google`. There's no provider by that name here, only `whatever`. Terraform works out that both mean `hashicorp/google` and carries on, but it warns on every run, and a reader who sees `provider "whatever"` next to `google_` resources has to puzzle out the connection.

So technically the name is yours to choose, and in practice it should always match the resource prefix, as it does everywhere else in this guide. That's also how you can tell, for any resource, which provider it comes from: take the prefix of its type, and look it up in `required_providers`.

The example uses `google`, as it should.

## 2. Two configurations of one provider

A `provider` block sets defaults, such as the region. Every subnet the google provider creates goes to that region, unless the resource says otherwise. What if you need resources in two regions?

You can configure the same provider more than once. Give the extra configurations an **`alias`**. The example's [`providers.tf`](../../examples/building-blocks/providers/providers.tf):

```hcl
# The default configuration: used by every google resource that doesn't
# say otherwise.
provider "google" {
  project = var.project_id
  region  = var.region
}

# A second configuration of the same provider, for another region.
# Resources use it only when they ask for it: provider = google.europe
provider "google" {
  alias   = "europe"
  project = var.project_id
  region  = "europe-west1"
}
```

And [`main.tf`](../../examples/building-blocks/providers/main.tf) creates a network with a subnet from each:

```hcl
resource "google_compute_network" "main" {
  name                    = "providers-demo"
  auto_create_subnetworks = false
}

# No region and no provider argument: the default configuration, us-central1.
resource "google_compute_subnetwork" "us" {
  name          = "providers-demo-us"
  network       = google_compute_network.main.id
  ip_cidr_range = "10.0.1.0/24"
}

# Same resource type, but created through the aliased configuration,
# so it lands in europe-west1.
resource "google_compute_subnetwork" "europe" {
  provider = google.europe

  name          = "providers-demo-europe"
  network       = google_compute_network.main.id
  ip_cidr_range = "10.0.2.0/24"
}
```

- **The block without an `alias` is the default configuration.** Every `google_` resource uses it, unless it says otherwise.
- **`provider = google.europe`** picks the aliased configuration: the provider's local name, a dot, and the alias.

Both configurations are the same provider, same source and same version. Think of them as two instances of one class, constructed with different arguments.

```bash
cd examples/building-blocks/providers
terraform init
terraform apply
```

The plan doesn't tell you much about where things will go: both subnets show `region = (known after apply)`, because neither sets a region of its own. The result does:

```text
google_compute_subnetwork.us: Creation complete after 14s [id=projects/tf-tutorial-3fa9c1/regions/us-central1/subnetworks/providers-demo-us]
google_compute_subnetwork.europe: Creation complete after 17s [id=projects/tf-tutorial-3fa9c1/regions/europe-west1/subnetworks/providers-demo-europe]

Apply complete! Resources: 3 added, 0 changed, 0 destroyed.

Outputs:

subnet_regions = {
  "europe" = "europe-west1"
  "us" = "us-central1"
}
```

```bash
gcloud compute networks subnets list --filter="network~providers-demo"
```

```text
NAME                   REGION        RANGE
providers-demo-us      us-central1   10.0.1.0/24
providers-demo-europe  europe-west1  10.0.2.0/24
```

Many google resources also take a `region` or `project` argument of their own, so for one resource that's often simpler. Aliases are worth it when several resources share the other settings, and above all for a **different project**: an alias with another `project`, and perhaps other credentials, manages resources there, such as DNS records in a shared networking project. A module can be handed an aliased configuration too, as [Writing Modules](../modules/writing-modules.md) shows.

Keep the network for the next step.

## 3. Which version is installed

`required_providers` says which versions are *acceptable*. To see which one is actually installed:

```bash
terraform version
```

```text
Terraform v1.17.3
on linux_amd64
+ provider registry.terraform.io/hashicorp/google v8.7.0
```

That's the version in the lock file, chosen within `~> 8.0`.

Now suppose you have to go back to the previous major version. In `versions.tf`, change the constraint to `< 8.0`, and plan:

```text
Error: Inconsistent dependency lock file

The following dependency selections recorded in the lock file are
inconsistent with the current configuration:
  - provider registry.terraform.io/hashicorp/google: locked version selection 8.7.0 doesn't match the updated version constraints "< 8.0.0"

To update the locked dependency selections to match a changed configuration,
run:
  terraform init -upgrade
```

Plain `terraform init` refuses too: the lock file says 8.7.0, and 8.7.0 is no longer allowed. `-upgrade` lets `init` choose again. Despite its name, it chooses the newest version the constraint allows, which here is a downgrade:

```bash
terraform init -upgrade
```

```text
- Finding hashicorp/google versions matching "< 8.0.0"...
- Installing hashicorp/google v7.46.2...
- Installed hashicorp/google v7.46.2 (signed by HashiCorp)
```

`terraform version` now shows `v7.46.2`, and `terraform plan` finds no changes: the network and subnets are the same, whichever provider version reads them. Changing the provider didn't change the state.

The plan found no differences, so nothing this configuration uses changed between 7.x and 8.x. It isn't always so. A major version can remove arguments, so the code may need changes, and a resource stored in state by a newer provider version can't always be read by an older one.

Change the constraint back to `~> 8.0`. `terraform version` still shows `v7.46.2`: changing the code doesn't change what's installed, and `plan` stops with the same `Inconsistent dependency lock file` error until you run `init` again. Run `terraform init -upgrade`:

```text
- Finding hashicorp/google versions matching "~> 8.0"...
- Installing hashicorp/google v8.12.0...
- Installed hashicorp/google v8.12.0 (signed by HashiCorp)
```

Not 8.7.0, where you started, but 8.12.0, or whichever 8.x is newest when you run it: `-upgrade` takes the newest version allowed, and newer 8.x releases had come out since the lock file was written. The lock file in the repository pins 8.7.0 on purpose, so restore it, and `init` installs exactly that again:

```bash
git checkout .terraform.lock.hcl
terraform init
```

```text
- Reusing version 8.7.0 of hashicorp/google from the dependency lock file
```

That's the lock file doing its job: whatever happened on your machine, the committed file decides which version everyone gets. [Providers & Version Pinning](../core-language/providers.md#upgrading-a-provider-on-purpose) in Part 6 shows how to upgrade on purpose.

## Best practices

- **Name each provider after its resource prefix**: `google` for `hashicorp/google`.
- **Use an `alias` for each extra configuration** of a provider, and leave the default without one.
- **Prefer a resource's own `region` or `project` argument** for one-off cases, and an alias when many resources, or a whole other project, need different settings.
- **Check `terraform version`** to see which provider versions are installed, not just which are allowed.
- **Change provider versions only with `init -upgrade`, and commit the lock file change on its own.**

## Clean up

```bash
terraform destroy
```

```text
Destroy complete! Resources: 3 destroyed.
```

If you changed `versions.tf` or the lock file, put them back, and remove the working directory:

```bash
git checkout versions.tf .terraform.lock.hcl
rm -rf .terraform
```

## Where Part 3 leaves you

Here's everything a Terraform configuration is made of, and how far you've come:

```mermaid
---
config:
  look: handDrawn
  theme: default
  themeVariables:
    fontFamily: '"Comic Sans MS", "Comic Sans", "Segoe Print", "Bradley Hand", cursive'
---
block-beta
  columns 4
  prov["🔌 Providers<br/>✅"]
  block:right:3
    columns 3
    mods["📦 Modules"]
    block:lang:2
      columns 2
      res["🏗️ Resources"] data["🔍 Data Sources"]
      vars["📥 Variables · 🧮 Locals"] outs["📤 Outputs"]
      provis["🪛 Provisioners, inside a resource"]:2
    end
    state["📄 State ✅"]:2 back["🪣 Backend ✅"]
  end

  classDef ctrl fill:#0F172A,stroke:#2563EB,stroke-width:2px,color:#FFFFFF
  classDef eng fill:#7B42BC,stroke:#4C1D95,stroke-width:3px,color:#FFFFFF
  classDef tgt fill:#0F172A,stroke:#16A34A,stroke-width:2px,color:#FFFFFF
  class res,data,vars,outs,provis,mods ctrl
  class prov,state,back tgt
  style right fill:#000000,stroke:#94A3B8,color:#FFFFFF
  style lang fill:#1E293B,stroke:#94A3B8,color:#FFFFFF
```

The green boxes, marked ✅, are what Part 3 covered; the blue ones are what's next:

| Building block | What it is | Where |
|---|---|---|
| **Providers** | the plugins that reach each platform | ✅ [Terraform Providers](terraform-providers.md) |
| **State** | Terraform's record of what it manages | ✅ [Terraform State](terraform-state.md); [Part 7](../state/state-basics.md) goes further |
| **Backend** | where the state is stored | ✅ [Backends in Terraform](backends.md) |
| **Resources** | the things Terraform creates and manages | [Part 4](../resources/intro-resources.md), next |
| **Data Sources** | things Terraform only reads | [Part 5](../data-sources/intro-data-sources.md) |
| **Variables, Locals, Outputs** | values coming in, computed inside, and going out | [Part 6](../core-language/variables-and-outputs.md) |
| **Provisioners** | commands run when a resource is created or destroyed, a last resort | first seen in [Resource Dependencies](../resources/resource-dependencies.md), explained in [Part 6](../core-language/meta-arguments.md#provisioners-a-last-resort) |
| **Modules** | all of the above, packaged for reuse | [Part 10](../modules/writing-modules.md) |

Provisioners are drawn with the blocks you write, but they live inside a resource: they're a feature of a resource block, not a kind of block of their own.

---

[← Terraform Providers](terraform-providers.md) · [↑ Contents](../../README.md) · [Introduction to Resources →](../resources/intro-resources.md)
