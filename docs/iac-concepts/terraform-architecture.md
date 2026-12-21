# Terraform's Architecture

> How Terraform manages resources in so many different places: Terraform core, providers, and state, what each one does, and where to find the providers you need.

---

Terraform manages Google Cloud, AWS, Azure, Kubernetes, GitHub, and thousands of other platforms. It doesn't do that by knowing all of their APIs. It has a **plugin architecture**: a small core that knows how to plan and apply changes, and **providers**, plugins that each know one platform's API.

## Core and providers

```mermaid
---
config:
  look: handDrawn
  theme: default
  themeVariables:
    fontFamily: '"Comic Sans MS", "Comic Sans", "Segoe Print", "Bradley Hand", cursive'
    clusterBkg: '#FAFAFA'
    clusterBorder: '#94A3B8'
    lineColor: '#64748B'
    edgeLabelBackground: '#475569'
  themeCSS: |
    .edgeLabel, .edgeLabel p, .edgeLabel span { color: #FFFFFF !important; }
---
flowchart LR
    subgraph eco["🧩 Terraform, on your machine or in CI"]
        direction LR
        core["🛠️ Terraform core<br/>config · graph · plan · state"]

        subgraph providers["🔌 Providers"]
            direction TB
            google["google"]
            aws["aws"]
            azure["azurerm"]
            more["…"]
        end

        core <==>|"plugin protocol"| google
        core <==> aws
        core <==> azure
        core <==> more
    end

    subgraph apis["🌐 Remote APIs"]
        direction TB
        gapi["Google Cloud APIs"]
        aapi["AWS APIs"]
        zapi["Azure APIs"]
        mapi["…"]
    end

    google -->|"HTTPS"| gapi
    aws --> aapi
    azure --> zapi
    more --> mapi

    classDef ctrl fill:#0F172A,stroke:#2563EB,stroke-width:2px,color:#FFFFFF
    classDef eng fill:#7B42BC,stroke:#4C1D95,stroke-width:3px,color:#FFFFFF
    classDef tgt fill:#0F172A,stroke:#16A34A,stroke-width:2px,color:#FFFFFF
    class core eng
    class google,aws,azure,more ctrl
    class gapi,aapi,zapi,mapi tgt
    style eco fill:#1E293B,stroke:#334155,color:#F1F5F9,fillStyle:solid
    style providers fill:#000000,stroke:#94A3B8,color:#FFFFFF,fillStyle:solid
    style apis fill:#000000,stroke:#94A3B8,color:#FFFFFF,fillStyle:solid
```

The two halves split the work:

| Terraform core | A provider |
|---|---|
| the `terraform` program you run | a separate program, one per platform |
| reads your `.tf` files | knows the **schema** of every resource it offers: which arguments exist, which are required, which force a replacement |
| builds the dependency graph and decides the order | **reads, creates, updates, and deletes** each resource by calling the platform's API |
| compares what you want with what exists, and computes the plan | handles the platform's details: authentication, retries, waiting for long operations to finish |
| keeps the state | returns each resource's attributes, such as IDs and IP addresses, to core |
| is the same whatever you manage | is released on its own schedule, separately from Terraform |

Core never calls a cloud API itself. When it needs to create `google_compute_network.demo_vpc`, it asks the google provider, and the provider makes the HTTPS calls to Google Cloud. Core starts each provider as a separate process on your machine and talks to it through the **plugin protocol**, a fixed contract that every provider implements.

Because the contract is fixed and public, **anyone can write a provider**. HashiCorp, cloud companies, and individuals write them in Go, usually with HashiCorp's [Terraform Plugin Framework](https://developer.hashicorp.com/terraform/plugin/framework). That's why there's a provider for almost anything with an API.

## Declaring and installing providers

Core doesn't come with any providers. You declare the ones a configuration needs, and Terraform downloads them. This is the block at the top of the [Terraform exercise](exercise-terraform.md):

```hcl
terraform {
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 8.0"
    }
  }
}
```

`source` says where to find the provider: `hashicorp/google` is short for `registry.terraform.io/hashicorp/google`, the google provider published by HashiCorp on the Terraform Registry. `version` says which versions are acceptable.

`terraform init` reads that block and installs the provider. In the exercise's directory:

```text
$ terraform init
Initializing the backend...

Initializing provider plugins...
- Reusing version 8.7.0 of hashicorp/google from the dependency lock file
- Installing hashicorp/google v8.7.0...
- Installed hashicorp/google v8.7.0 (signed by HashiCorp)

Terraform has been successfully initialized!
```

The provider lands in a hidden `.terraform/` directory, as an ordinary program:

```text
.terraform/providers/registry.terraform.io/hashicorp/google/8.7.0/linux_amd64/
├── LICENSE.txt
└── terraform-provider-google_v8.7.0_x5      ← about 135 MB
```

The `.terraform.lock.hcl` file records the exact version installed, so the next `init`, on your machine or a teammate's, installs the same one. [Providers & Version Pinning](../core-language/providers.md) in Part 6 covers version constraints and the lock file.

## State: what core remembers

Core keeps one more thing between runs: the **state**, a file that lists every real object this configuration manages, matched to the resource in the code that created it. It's how Terraform knows that `google_compute_network.demo_vpc` in your code *is* the network `demo-vpc` in your project, and which objects are its own to change or delete.

Here's how the three pieces work together on one run:

```mermaid
---
config:
  theme: default
  themeVariables:
    fontFamily: '"Comic Sans MS", "Comic Sans", "Segoe Print", "Bradley Hand", cursive'
    actorBkg: '#0F172A'
    actorBorder: '#7B42BC'
    actorTextColor: '#FFFFFF'
    actorLineColor: '#94A3B8'
    signalColor: '#94A3B8'
    signalTextColor: '#FFFFFF'
    labelBoxBkgColor: '#7B42BC'
    labelBoxBorderColor: '#7B42BC'
    labelTextColor: '#FFFFFF'
    loopTextColor: '#FFFFFF'
---
sequenceDiagram
    participant You as 👩‍💻 you
    participant Core as 🛠️ Terraform core
    participant State as 🗄️ state
    participant Prov as 🔌 google provider
    participant API as ☁️ Google Cloud APIs

    rect rgb(0, 0, 0)
    You->>Core: terraform plan
    Core->>State: which objects do I manage?
    State-->>Core: each one's last-known settings
    Core->>Prov: read each one's current settings
    Prov->>API: GET …
    API-->>Prov: how each object looks now
    Prov-->>Core: the refreshed settings
    Core->>Prov: what would it take to match the code?
    Prov-->>Core: the proposed changes
    Core-->>You: the plan
    You->>Core: terraform apply, then yes
    loop each change, in graph order
        Core->>Prov: create, update, or delete
        Prov->>API: POST, PATCH, DELETE …
        API-->>Prov: the result
        Prov-->>Core: the new attributes: IDs, addresses
        Core->>State: record it
    end
    Core-->>You: Apply complete!
    end
```

1. **Plan.** Core reads your code and the state, asks the provider to read each managed object's current settings from the API, and asks it what changes would make each one match your code. The result is the plan.
2. **Apply.** Core walks the dependency graph and asks the provider to make each change, in parallel where it can. The provider calls the API and reports back each object's attributes, and core writes them to the state as each change finishes, not once at the end. That's why a failed apply keeps what it finished.

State is central enough to get chapters of its own: [State & Drift](../state/state-basics.md) and [Remote Backend on GCS](../state/remote-backend.md) in Part 7.

## The Terraform Registry

The [Terraform Registry](https://registry.terraform.io) is where providers come from, and the most useful reference you'll have. Its two main sections are:

- **Providers**: the plugins described above. The Registry lists thousands.
- **Modules**: reusable packages of resources, which Part 10 covers in [Using Registry Modules](../modules/registry-modules.md).

### Tiers: who publishes a provider

Every provider's page shows its **tier**:

- **Official**: published and maintained by HashiCorp, such as `hashicorp/google`.
- **Partner**: published by another company, usually the platform's own maker, and verified by HashiCorp.
- **Community**: published by anyone, and not checked by HashiCorp.

A community provider can be perfectly good, but check it as you would any dependency: who maintains it, when it was last released, and whether its issues get answers. [Who publishes a provider](../core-language/providers.md#who-publishes-a-provider) goes further.

### Tour the google provider

Open [registry.terraform.io/providers/hashicorp/google](https://registry.terraform.io/providers/hashicorp/google/latest). The page is laid out like every other provider's:

- The **Official** badge, and the latest version.
- **Use Provider**, top right: the `required_providers` block to copy into your configuration, the same one as above.
- **Documentation**: a page for every resource and data source the provider offers, grouped by service in the left-hand menu.

In the left-hand menu, open **Compute Engine** and find **google_compute_network**: the VPC from the exercise. Its page starts with **Example Usage**, working configurations to start from. Then:

- **Argument Reference** lists everything you can set, each marked **Required** or **Optional**. `name` is required. `auto_create_subnetworks` is optional, but leaving it out gives you an auto-mode network, with a subnet in every region: that's why the exercise sets it to `false`.
- **Attributes Reference** lists values you can read once the network exists. `id` is the one the exercise's subnets referred to.

Whenever you're unsure how to configure something, this page is the first place to look. [Reading the provider docs](../core-language/resources-and-data-sources.md#reading-the-provider-docs) in Part 6 walks through every section of a resource page.

## Best practices

- **Use official or partner providers when one exists**, and check community providers like any other dependency.
- **Copy the `required_providers` block from Use Provider**, then pin the version on purpose.
- **Commit the lock file, not `.terraform/`.** The lock file makes every `init` install the same version; `.terraform/` is downloaded again by `init`.
- **Read the resource's page on the Registry** before writing it, and keep it open while you do.

---

[← Why Terraform?](why-terraform.md) · [↑ Contents](../../README.md) · [Stages of Provisioning Infrastructure →](provisioning-stages.md)
