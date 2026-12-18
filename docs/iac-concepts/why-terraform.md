# Why Terraform?

> What sets Terraform apart from other Infrastructure as Code tools: any platform, one workflow, modules, parallel changes, a plan before every apply, guards against mistakes, and state.

---

Terraform isn't the only tool that provisions infrastructure from code. **AWS CloudFormation** does it mainly for AWS. **Pulumi** does it in general-purpose languages such as Python and TypeScript. On Google Cloud, **Infrastructure Manager** is a managed service that runs Terraform for you. [What is Terraform?](../getting-started/what-is-terraform.md#three-kinds-of-iac-tool) placed these among the other kinds of IaC tool; this chapter looks at what makes Terraform the common choice among them, and where it falls short.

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

This guide does it on a larger scale in Part 8: the `google` provider builds a GKE cluster, and the `kubernetes` and `helm` providers deploy a model server onto it.

## 2. One workflow, whatever the platform

Because the platforms live in providers, the way you work is the same everywhere: the same language, the same `plan` and `apply`, the same state, the same modules. Someone who knows Terraform on Google Cloud can read a configuration for AWS or GitHub and know how to run it.

What doesn't carry over is the resources themselves. A Google Cloud VPC is a `google_compute_network`; an AWS VPC is an `aws_vpc`, with different arguments, because the two clouds work differently. You saw it in the exercise: AWS needs gateways and route tables that GCP creates for you. Terraform gives you one way of working across platforms, not one configuration that runs on all of them. Moving a system from one cloud to another still means rewriting its resources.

## 3. Modules

A **module** packages a group of resources behind a few inputs, such as "a VPC with its subnets and Cloud NAT, for a given region and IP range". You call it like a function, as many times as you need, and combine modules into bigger systems. Teams publish modules for each other, and the Registry has public ones, such as Google's own [`terraform-google-modules`](https://registry.terraform.io/namespaces/terraform-google-modules).

Part 7 covers modules in depth: [Writing Modules](../modules/writing-modules.md), [Using Registry Modules](../modules/registry-modules.md), and [Environments](../modules/environments.md).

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

Terraform separates **deciding** what to change from **changing** it. `terraform plan` shows every create, update, and delete it would make, and changes nothing. `terraform apply` makes the changes, after showing the plan again and asking you to confirm. You can also save a plan to a file and apply exactly that plan later, which is how teams review a change before it runs. [Core Workflow](../getting-started/core-workflow.md#7-saved-plans-apply-exactly-what-you-reviewed) shows both.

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
- **You look after the state.** It can hold secrets, and two people writing it at once can corrupt it, so where it's stored, who can read it, and locking it are your job, unless a managed service such as Infrastructure Manager does it for you. Part 4 covers this in [State & Drift](../state/state-basics.md) and [Remote Backend on GCS](../state/remote-backend.md).
- **It isn't continuous.** Terraform changes things only when you run it, unlike a Kubernetes controller that keeps fixing drift on its own. See [If you know Kubernetes](../getting-started/what-is-terraform.md#if-you-know-kubernetes-the-one-big-difference).
- **It's source-available, not open source.** HashiCorp's license restricts building a competing product, not using Terraform. If that matters to you, OpenTofu is the open-source fork: see [Terraform vs. OpenTofu](../getting-started/what-is-terraform.md#terraform-vs-opentofu).

## Best practices

- **Pick one IaC tool per system**, so every resource has one owner.
- **Choose by your platforms and your team**: Terraform for many platforms and a plain declarative language, Pulumi if your team would rather write a programming language.
- **Pin provider versions**, because providers are where most changes come from. [Providers & Version Pinning](../core-language/providers.md) shows how.
- **Use modules for anything you build more than once.**

---

[← Exercise: Creating Infrastructure with Terraform](exercise-terraform.md) · [↑ Contents](../../README.md) · [Terraform's Architecture →](terraform-architecture.md)
