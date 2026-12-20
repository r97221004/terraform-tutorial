# Terraform Providers

> What every provider adds, why each one must be declared, where provider configuration lives and how modules inherit it, and how versions are pinned.

---

[Terraform's Architecture](../iac-concepts/terraform-architecture.md#core-and-providers) showed the split: **Terraform core** reads your configuration, plans, and keeps state, but never calls a cloud API itself. A **provider** does that: a separate program that knows one platform, such as Google Cloud, AWS, or Azure, and turns Terraform's requests into calls to that platform's API.

You've used providers in every example so far. This chapter looks at the rules they follow.

## Each provider adds resource types and data sources

Terraform on its own can't create a single thing. Every resource type and data source you can use comes from a provider: `google_storage_bucket` and the `google_project` data source from `google`, `random_id` from `random`. The part of the type before the first `_` usually names the provider.

Each provider documents what it offers on the [Terraform Registry](../iac-concepts/terraform-architecture.md#the-terraform-registry), with a page per resource type and data source.

## Providers are released separately

Providers aren't part of Terraform. Each is its own program, with its own releases, plugged into Terraform through a fixed, public **plugin protocol**. Two things follow:

- **Anyone can write a provider** for anything with an API. That's why the Registry has thousands: clouds, but also GitHub, Datadog, Cloudflare, Kubernetes, and many more.
- **Providers have versions of their own.** The google provider releases about every week, independently of Terraform. That's why you pin them, as the last section shows.

## Declare every provider you use

A configuration has to declare its providers in `required_providers`, as [Terraform Configuration](terraform-configuration.md#required_providers-which-providers) showed. Strictly speaking, Terraform can work without it, but only by guessing. Given just this:

```hcl
resource "random_pet" "name" {}
```

`init` takes the prefix, `random`, assumes the publisher is `hashicorp`, and installs the newest version there is:

```text
Initializing provider plugins...
- Finding latest version of hashicorp/random...
- Installing hashicorp/random v3.9.1...
- Installed hashicorp/random v3.9.1 (signed by HashiCorp)
```

That happened to work, but with no version constraint at all. And the guess is wrong for any provider not published by HashiCorp. A `kubectl_manifest` resource comes from a community provider, such as `alekc/kubectl`, not from `hashicorp/kubectl`, which doesn't exist:

```text
Error: Failed to query available provider packages

Could not retrieve the list of available versions for provider
hashicorp/kubectl: provider registry registry.terraform.io does not have a
provider named registry.terraform.io/hashicorp/kubectl

All modules should specify their required_providers so that external
consumers will get the correct providers when using a module.
```

Declared, it installs without trouble:

```hcl
required_providers {
  kubectl = {
    source  = "alekc/kubectl"
    version = "~> 3.0"
  }
}
```

```text
- Finding alekc/kubectl versions matching "~> 3.0"...
- Installing alekc/kubectl v3.0.3...
- Installed alekc/kubectl v3.0.3 (self-signed, key ID 772FB27A86DAFCE7)
Partner and community providers are signed by their developers.
```

Note `self-signed`: a community provider is signed by its own developer, not by HashiCorp, so whether to trust it is your call ([tiers](../iac-concepts/terraform-architecture.md#tiers-who-publishes-a-provider)).

Declare every provider, with a `source` and a `version`, even the ones Terraform could guess. That's the one place a reader can see every dependency.

## Configure providers in the root module

Declaring a provider says *which* provider. A **`provider` block** says *how* it should work: which project and region, which credentials, which defaults. For example:

```hcl
provider "google" {
  project = var.project_id
  region  = var.region

  # Added to every resource this provider creates that supports labels.
  default_labels = {
    managed-by = "terraform"
  }
}
```

- **The label** is the provider's name from `required_providers`.
- **The arguments** are the provider's own; each provider documents them on its Registry page. Credentials aren't among them here: the google provider finds your Application Default Credentials on its own, and that's how it should be.
- **No block at all** is fine for a provider that needs no settings. `random` has none, so configurations that use it have no `provider "random"` block, and Terraform uses an empty configuration.

Provider configuration belongs in the **root module**, the directory you run Terraform in. A child module declares which providers it needs, but never configures them: it uses its caller's configuration, which, through however many levels of modules, comes from the root module.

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
    subgraph root["📁 root module"]
        req1["📋 required_providers<br/>google ~> 8.0"]
        cfg["⚙️ provider #quot;google#quot;<br/>project · region · default_labels"]
    end
    subgraph child["📁 a child module"]
        req2["📋 required_providers<br/>google >= 8.0"]
        res["🪣 its google resources<br/>no provider block"]
    end
    gapi["🌐 Google Cloud APIs"]

    cfg ==>|"inherited"| res
    res -->|"via the google provider"| gapi

    classDef ctrl fill:#0F172A,stroke:#2563EB,stroke-width:2px,color:#FFFFFF
    classDef eng fill:#7B42BC,stroke:#4C1D95,stroke-width:3px,color:#FFFFFF
    classDef tgt fill:#0F172A,stroke:#16A34A,stroke-width:2px,color:#FFFFFF
    class req1,req2,res ctrl
    class cfg eng
    class gapi tgt
    style root fill:#000000,stroke:#94A3B8,color:#FFFFFF,fillStyle:solid
    style child fill:#000000,stroke:#94A3B8,color:#FFFFFF,fillStyle:solid
```

Keeping configuration in the root lets the caller decide where a module's resources go: one module, used by several configurations, each with its own project. A module with its own `provider` block loses that, and can't be used with `count` or `for_each`. [Writing Modules](../modules/writing-modules.md) in Part 10 covers this in full, and [Exercise: Working with Providers](exercise-providers.md) next shows how to configure the same provider more than once.

## Pin versions, and commit the lock file

Provider versions use the same constraints as `required_version`, covered in [Terraform Configuration](terraform-configuration.md#version-constraints): `~> 8.0` in a root module allows any 8.x. A module states only a minimum, `>= 8.0`, and leaves the exact choice to the root module.

The **dependency lock file**, `.terraform.lock.hcl`, records the exact version `init` selected, and every later `init` installs that same version. **Commit it**: it's how your laptop, your teammates', and CI all get the same provider. Without it, the first `init` on each machine picks whatever is newest that day. [Providers & Version Pinning](../core-language/providers.md) in Part 6 covers constraints, the lock file, and upgrades in depth.

## Best practices

- **Declare every provider in `required_providers`**, with a `source` and a `version`, even the ones Terraform could guess.
- **Configure providers only in the root module.** Modules declare what they need, with a minimum version, and inherit the configuration.
- **Keep credentials out of `provider` blocks.** The google provider uses Application Default Credentials.
- **Use `default_labels`** for labels every resource should carry, instead of repeating them.
- **Commit `.terraform.lock.hcl`.**

---

[← Exercise: Partial Backend Configuration](exercise-partial-backend.md) · [↑ Contents](../../README.md) · [Exercise: Working with Providers →](exercise-providers.md)
