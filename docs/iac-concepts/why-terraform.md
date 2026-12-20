# Why Terraform?

> What sets Terraform apart from other Infrastructure as Code tools, where it fits among the kinds of IaC tool, and where it falls short, OpenTofu included.

---

Terraform isn't the only tool that provisions infrastructure from code. **AWS CloudFormation** does it mainly for AWS. **Pulumi** does it in general-purpose languages such as Python and TypeScript. On Google Cloud, **Infrastructure Manager** is a managed service that runs Terraform for you. This chapter looks at what makes Terraform the common choice among them, where it fits among other kinds of IaC tool, and where it falls short.

## 1. Any platform, through providers

Terraform reaches each platform through a **provider**, a plugin for that platform's API; [Terraform's Architecture](terraform-architecture.md) shows how the pieces fit. What matters here is how many there are. The [Terraform Registry](https://registry.terraform.io/browse/providers) lists thousands: every major cloud, on-premises platforms such as VMware vSphere, Kubernetes, and services such as GitHub, Cloudflare, and Datadog.

One configuration can use several providers at once, and resources from different providers can refer to each other. A small example: the `random` provider makes a suffix, and the `google` provider uses it in a bucket name.

```hcl
# random: a short suffix, because bucket names are global.
resource "random_id" "suffix" {
  byte_length = 3
}

# google: the bucket, named with the suffix from another provider.
resource "google_storage_bucket" "models" {
  name                        = "models-${random_id.suffix.hex}"
  location                    = "US-CENTRAL1"
  uniform_bucket_level_access = true
}
```

This guide does it on a larger scale in Part 11: the `google` provider builds a GKE cluster, and the `kubernetes` and `helm` providers deploy a model server onto it.

## 2. One workflow, whatever the platform

Because the platforms live in providers, the way you work is the same everywhere: the same language, the same `plan` and `apply`, the same state, the same modules. Someone who knows Terraform on Google Cloud can read a configuration for AWS or GitHub and know how to run it.

What doesn't carry over is the resources themselves. A Google Cloud VPC is a `google_compute_network`; an AWS VPC is an `aws_vpc`, with different arguments, because the two clouds work differently. You saw it in the exercise: AWS needs gateways and route tables that GCP creates for you. Terraform gives you one way of working across platforms, not one configuration that runs on all of them. Moving a system from one cloud to another still means rewriting its resources.

## 3. Modules

A **module** packages a group of resources behind a few inputs, such as "a VPC with its subnets and Cloud NAT, for a given region and IP range". You call it like a function, as many times as you need, and combine modules into bigger systems. Teams publish modules for each other, and the Registry has public ones, such as Google's own [`terraform-google-modules`](https://registry.terraform.io/namespaces/terraform-google-modules).

Part 10 covers modules in depth: [Writing Modules](../modules/writing-modules.md), [Using Registry Modules](../modules/registry-modules.md), and [Environments](../modules/environments.md).

## 4. Changes in parallel

Terraform builds a **dependency graph** from the references in your code, then changes everything it can at the same time, and only waits where one resource needs another. Here's the apply of the [Terraform exercise](exercise-terraform.md) network, from a real run:

```text
google_compute_network.demo_vpc: Creating...
google_compute_network.demo_vpc: Creation complete after 23s
google_compute_router.demo_router: Creating...
google_compute_subnetwork.public_subnet: Creating...
google_compute_subnetwork.private_subnet: Creating...
google_compute_router.demo_router: Creation complete after 15s
google_compute_subnetwork.private_subnet: Creation complete after 25s
google_compute_router_nat.demo_nat: Creating...
google_compute_router_nat.demo_nat: Creation complete after 6s
google_compute_subnetwork.public_subnet: Creation complete after 37s
Apply complete! Resources: 5 added, 0 changed, 0 destroyed.
```

The VPC comes first, because everything refers to it. Then the router and both subnets start together. The NAT starts as soon as the router and the private subnet are done, while the public subnet is still being created. Done one after another, the same steps would take about 23 + 15 + 25 + 37 + 6 = 106 seconds; in parallel, about a minute. By default Terraform runs up to 10 operations at once.

## 5. A plan before every apply

Terraform separates **deciding** what to change from **changing** it. `terraform plan` shows every create, update, and delete it would make, and changes nothing. `terraform apply` makes the changes, after showing the plan again and asking you to confirm. You can also save a plan to a file and apply exactly that plan later, which is how teams review a change before it runs. [Exercise: Exploring the Most Common CLI Commands](../building-blocks/exercise-cli.md#save-the-plan-with--out) shows both.

## 6. Guards and checks

Terraform gives you several ways to stop mistakes before they reach your infrastructure:

| Guard | What it does | Covered in |
|---|---|---|
| `prevent_destroy` | Terraform refuses any plan that would delete the resource | [Meta-Arguments](../core-language/meta-arguments.md#prevent_destroy-a-guard-against-deletion) |
| `deletion_protection` | an argument on some google resources, such as GKE clusters, that blocks deletion | [GKE Cluster](../ai-infra/gke-cluster.md#deletion_protection) |
| Variable validation | rejects input values that break your rules | [Variables, Locals & Outputs](../core-language/variables-and-outputs.md#validation-rules) |
| Preconditions and postconditions | check assumptions about resources before and after they change | [Meta-Arguments](../core-language/meta-arguments.md#precondition-and-postcondition-assumptions-checked) |

## 7. State

Terraform keeps a record, called **state**, of every real object it manages. That's what keeps plans fast and safe as a project grows: Terraform doesn't search your whole project to find what's its own, it looks up exactly the objects the state lists, and it can delete things in the right order even after their code is gone. A plan still reads each of those objects from the API, to catch drift, so a plan over thousands of resources takes time; the state keeps it from taking far longer.

What state holds, and how Terraform uses it on every run, is part of [Terraform's Architecture](terraform-architecture.md).

## Where Terraform fits

### Three kinds of IaC tool

"Infrastructure as Code" covers tools that solve different problems. They fall into three broad categories:

| Category | What it does | Examples | In an AI platform |
|---|---|---|---|
| **Provisioning** | Creates and wires up the infrastructure itself: networks, clusters, buckets, IAM | **Terraform**, OpenTofu, Pulumi, AWS CloudFormation | VPC, GKE cluster, GPU node pool, model bucket |
| **Server templating** | Builds an image with the software already baked in, so every machine or container starts identical | Docker, Packer, Vagrant (local dev VMs) | The vLLM container image; a VM image with GPU drivers preinstalled |
| **Configuration management** | Installs and configures software on machines that already exist, and keeps them that way | Ansible, Puppet, SaltStack, Chef | Packages and drivers on a bare-metal GPU box |

They're layers, not rivals. A templating tool builds the image, a provisioning tool creates the machines or cluster that run it, and configuration management handles whatever still has to change on a running machine:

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
    tpl["📦 Server templating<br/>Docker · Packer"]
    img[("🖼️ image<br/>container or VM")]
    prov["🏗️ Provisioning<br/>Terraform"]
    infra["☁️ GKE cluster · VMs<br/>network · IAM"]
    cfg["🔧 Configuration mgmt<br/>Ansible"]

    tpl -->|"builds"| img
    prov -->|"creates"| infra
    img -->|"runs on"| infra
    cfg -. "changes VMs in place" .-> infra

    classDef eng fill:#7B42BC,stroke:#4C1D95,stroke-width:3px,color:#FFFFFF
    classDef tgt fill:#0F172A,stroke:#16A34A,stroke-width:2px,color:#FFFFFF
    classDef ctrl fill:#0F172A,stroke:#2563EB,stroke-width:2px,color:#FFFFFF
    class prov eng
    class img,infra tgt
    class tpl,cfg ctrl
```

The boundaries blur: Ansible has modules that create cloud resources, and Terraform can pass a startup script to a VM. The categories describe what each tool is *best* at. One difference matters when they overlap: Terraform keeps state, so deleting a resource from your code deletes it from the cloud. Ansible works from an inventory and has no record of what it created, so removing a task from a playbook leaves the resource behind.

### Mutable vs. immutable infrastructure

The categories also reflect two ways of changing a running system:

- **Mutable**: update servers in place. Configuration management connects to each machine, or runs an agent on it, and upgrades the driver. It's quick, but each run can leave machines slightly different, especially when one fails halfway, and over time servers become "snowflakes" that nobody can rebuild exactly.
- **Immutable**: never modify, replace. Build a new image with the new driver, then let Terraform (or a Kubernetes rollout) swap the old machines for new ones. Every machine matches the image, and rolling back means going back to the previous image.

GKE node pools and containers push you toward the immutable approach: you change the node image or the container tag, and nodes or Pods are replaced rather than patched. That's why this guide uses Terraform and container images, and doesn't need a configuration management tool. Even GPU drivers aren't installed by a tool you run: GKE installs them on each new GPU node ([GPU Node Pools](../ai-infra/gpu-node-pools.md#drivers-let-gke-install-them)).

### The rest of the toolchain

Most real platforms combine IaC with a few other tools:

| Tool | Best at | Example in an AI platform |
|---|---|---|
| **gcloud / Console** | One-off inspection and debugging | `gcloud container clusters list`, checking quotas |
| **Helm / kubectl** | Deploying apps *onto* Kubernetes | The vLLM Deployment, Prometheus |
| **Argo CD / Flux** | Continuously syncing Kubernetes apps from Git | Keeping model-serving releases in sync |

A common split, and the one this guide follows: **Terraform builds the platform** (network, cluster, node pools, IAM, storage), and Kubernetes tooling deploys the workloads that run on it. Terraform *can* deploy onto Kubernetes too, and you'll do that in [Kubernetes & Helm Providers](../ai-infra/kubernetes-and-helm.md), along with the trade-offs.

## How it compares

| | Terraform | CloudFormation | Pulumi | Infrastructure Manager |
|---|---|---|---|---|
| Platforms | any, through providers | AWS, plus third-party types from the CloudFormation registry | any, through providers (many adapted from Terraform's) | Google Cloud |
| Language | HCL | YAML or JSON | TypeScript, Python, Go, C#, Java, YAML, or HCL | HCL: it runs Terraform configurations |
| State | a file you store, such as in a GCS bucket | kept by AWS | Pulumi Cloud, or a backend you store | kept by Google |
| Preview before applying | `terraform plan` | change sets | `pulumi preview` | previews, which run a Terraform plan |

Terraform's mix of any platform, a plain declarative language, and a large community of providers and modules is why it's one of the most widely used. On Google Cloud there's a bonus: Infrastructure Manager runs Terraform configurations, so what you learn here isn't tied to running Terraform yourself. It supports only some Terraform versions, so check its list before you move a configuration to it.

## Where it falls short

No tool is best at everything. Know Terraform's limits before you rely on it:

- **HCL isn't a general-purpose language.** Loops, conditionals, and functions cover most needs, but complex logic is easier in Pulumi's real programming languages.
- **You look after the state.** It can hold secrets, and two people writing it at once can corrupt it, so where it's stored, who can read it, and locking it are your job, unless a managed service such as Infrastructure Manager does it for you. Part 7 covers this in [State & Drift](../state/state-basics.md) and [Remote Backend on GCS](../state/remote-backend.md).
- **It isn't continuous.** Terraform changes things only when you run it. If you know Kubernetes, this is the one big difference: both are declarative, but a Kubernetes controller is a loop that never stops, so delete a Pod and it's back within seconds. Delete a bucket by hand and it stays deleted until someone runs `terraform plan` and `apply` again. That's why teams run `plan` on a schedule in CI to detect drift (see [CI/CD](../team-workflow/ci-cd.md#drift-detection-every-night)), and why "nobody touches prod by hand" is a team rule rather than something Terraform can enforce.
- **It's source-available, not open source.** See [Terraform vs. OpenTofu](#terraform-vs-opentofu), below.

### Terraform vs. OpenTofu

In 2023 HashiCorp moved Terraform from an open-source license to the source-available **Business Source License (BSL)**. The community forked the last open-source version as **[OpenTofu](https://opentofu.org)**, now a Linux Foundation project.

- For learning, and for using Terraform to manage your own infrastructure, the BSL changes nothing. It restricts building a competing commercial product, not using the tool.
- The two are still largely compatible: same HCL, same providers, and nearly the same CLI (`tofu plan` instead of `terraform plan`). Newer features have started to diverge.

This guide uses **Terraform**, but almost everything here works unchanged on OpenTofu.

## Best practices

- **Pick one IaC tool per system**, so every resource has one owner.
- **Choose by your platforms and your team**: Terraform for many platforms and a plain declarative language, Pulumi if your team would rather write a programming language.
- **Pin provider versions**, because providers are where most changes come from. [Providers & Version Pinning](../core-language/providers.md) shows how.
- **Use modules for anything you build more than once.**
- **Prefer replacing to patching.** Bake software into images and let Terraform or a rollout replace machines, rather than changing them in place.
- **Keep Terraform for the platform, and use Kubernetes tooling for the apps.** Mixing fast-changing app releases into infrastructure code slows both down.

---

[← Exercise: Creating Infrastructure with Terraform](exercise-terraform.md) · [↑ Contents](../../README.md) · [Terraform's Architecture →](terraform-architecture.md)
