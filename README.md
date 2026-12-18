# Terraform in Practice

<p align="center">
  <img src="docs/images/terraform-logo.svg" width="120" alt="Terraform logo" />
</p>

> _Learn Terraform on Google Cloud by building real infrastructure, one resource at a time, ending with a GPU-backed LLM platform on GKE._

![Terraform](https://img.shields.io/badge/Terraform-1.11%2B-844FBA?logo=terraform&logoColor=white)
![Cloud](https://img.shields.io/badge/Cloud-Google%20Cloud-4285F4?logo=googlecloud&logoColor=white)
![Focus](https://img.shields.io/badge/Focus-DevOps%20%2B%20AI%20Infra-0F766E)
[![CI](https://github.com/r97221004/terraform-tutorial/actions/workflows/ci.yml/badge.svg)](https://github.com/r97221004/terraform-tutorial/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-green)](LICENSE)

> **Problem**: Clicking through the Cloud Console or pasting `gcloud` commands works once. Then nobody remembers which flags built prod, staging has quietly drifted away from it, and rebuilding after a mistake takes a week of archaeology.
>
> **Solution**: Terraform lets you *declare* your infrastructure in code, shows you a diff (`plan`) before it changes anything, and records what it manages in *state*, so every environment is reviewable, repeatable, and disposable.

Many Terraform tutorials stop at "create one VM". This one keeps going to the infrastructure that DevOps and AI-infra engineers actually run: **IAM done right, private networking, remote state, modules, CI/CD without keys, and GKE with GPU node pools serving a model**.

Every concept comes with a runnable example under `examples/`. They all build toward one concrete outcome: **an LLM inference platform on GKE**: a custom VPC, a GKE cluster, a Spot GPU node pool that scales to zero, a GCS bucket for model weights, Workload Identity, and vLLM serving a small open model. Then you tear it all down and confirm the bill stops.

> **No prior Terraform experience assumed.** If you're new to Terraform, read top to bottom. If you already know the basics, jump to the [Table of Contents](#table-of-contents). Kubernetes basics help in Part 9; see the companion [k8s-tutorial](https://github.com/r97221004/k8s-tutorial).

**What you'll have built by the end of Part 9:**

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
flowchart TB
    you(["👩‍💻 you / CI<br/>terraform plan · apply"])
    state[("🗄️ GCS bucket<br/>remote state + lock")]

    subgraph project["☁️ Your GCP project"]
        direction TB

        subgraph vpc["🌐 Private VPC"]
            direction TB

            subgraph gke["☸️ GKE cluster"]
                direction LR
                sys["⚙️ system pool<br/>CPU nodes"]
                gpu["🎮 GPU pool<br/>L4 · Spot · scale-to-zero"]
                vllm["🤖 vLLM Pod<br/>serves the model"]
                gpu --> vllm
            end
        end

        models[("📦 GCS bucket<br/>model weights")]
        ar[("🐳 Artifact Registry<br/>images")]
        iam["🔐 IAM<br/>service accounts"]
    end

    you ==>|"desired state"| project
    you <-->|"read / write"| state
    vllm -. "Workload Identity<br/>no keys" .-> models
    vllm -. pulls image .-> ar
    iam -. least privilege .-> vllm

    classDef ctrl fill:#0F172A,stroke:#2563EB,stroke-width:2px,color:#FFFFFF
    classDef eng fill:#7B42BC,stroke:#4C1D95,stroke-width:3px,color:#FFFFFF
    classDef tgt fill:#0F172A,stroke:#16A34A,stroke-width:2px,color:#FFFFFF
    class you ctrl
    class state eng
    class sys,gpu,vllm,models,ar,iam tgt
    style project fill:#1E293B,stroke:#334155,color:#F1F5F9,fillStyle:solid
    style vpc fill:#000000,stroke:#94A3B8,color:#FFFFFF,fillStyle:solid
    style gke fill:#000000,stroke:#94A3B8,color:#FFFFFF,fillStyle:solid
```

> Every box above is a Terraform resource you write, `plan`, and understand. There's no ClickOps step hiding underneath.

## What You'll Learn

By the end you'll be able to:

- **Explain the Terraform model**: configuration, providers, the plan/apply loop, and why state exists.
- **Write idiomatic HCL**: variables, outputs, `for_each`, `lifecycle`, and functions, without copy-paste.
- **Run state like a team**: a GCS backend with locking, plus drift detection and refactoring with `moved`, `import`, and `removed`.
- **Build GCP foundations correctly**: enabled APIs, least-privilege IAM (and the `_iam_policy` vs. `_iam_member` trap), and secrets.
- **Provision core GCP services**: a private VPC with Cloud NAT and tight firewall rules, buckets whose data gets cheaper as it ages, VMs with their own identity, and containers that scale to zero.
- **Package and promote**: write your own modules, consume registry modules, and separate dev from prod.
- **Stand up AI infrastructure**: GKE, GPU node pools with Spot and scale-to-zero, Workload Identity, and model storage.
- **Ship it safely**: `terraform test`, linting, security scanning, and GitHub Actions that authenticate to GCP with no JSON keys.

Every section is hands-on: you write some HCL, run `terraform plan`, read the diff, and `apply` it.

## Prerequisites

- A Linux, macOS, or WSL2 shell with basic command-line familiarity.
- Terraform **1.11+**. [Setup](docs/getting-started/setup.md) installs it. That's all Parts 1 and 4 need: they run on your own machine.
- From the [exercises in Part 2](docs/iac-concepts/exercise-manual.md) on, a **Google Cloud account with billing enabled**, and the **gcloud CLI**, which the [last exercise in Part 2](docs/iac-concepts/exercise-stages.md) has you install. Free trial credit covers every part except Part 9, but **free trial accounts can't use GPUs**: Part 9 needs a paid account (your remaining credit carries over) and GPU quota. [Connecting to GCP](docs/state/google-provider.md) walks you through all of it.

> 💸 **About cost.** Parts 1 and 4 cost nothing: they only create local files. Parts 2 and 3 build a small network and a state bucket, with nothing running in them, for next to nothing. Parts 5–8 use resources that are free or cost cents (GCS buckets, VPCs, service accounts, firewall rules). Part 9 runs **GKE and GPUs, which bill by the hour**. Every chapter ends with a cleanup step, and Part 2's first exercise starts by having you create a **budget alert** before any cloud resource. Use a dedicated sandbox project so that deleting the whole project is always your last-resort cleanup.

> 📋 **About the output shown.** Plans, errors, and test results in the docs come from real runs of Terraform 1.16 and google provider 8.7, against a sandbox project ID or local mock APIs, and of Terraform 1.17 for the local-only chapters and Part 2. Your project ID, project number, emails, lock IDs, and timestamps will differ; a few outputs that depend on running cloud resources (such as `kubectl get nodes`) are illustrative and say so where it matters.

Before starting, check that Terraform works:

```bash
terraform version                          # Terraform v1.11 or newer
```

If it doesn't, follow [Setup](docs/getting-started/setup.md). The GCP setup comes later, in [Connecting to GCP](docs/state/google-provider.md).

## Table of Contents

**Part 1 — Getting Started**

- [**What is Terraform?**](docs/getting-started/what-is-terraform.md): Infrastructure as Code, and the one idea behind everything.
- [**Setup**](docs/getting-started/setup.md): install Terraform; the Google Cloud tools come later.
- [**Core Workflow**](docs/getting-started/core-workflow.md): `init` → `plan` → `apply` → `destroy` on local resources, no cloud account needed.
- [**Anatomy of HCL**](docs/getting-started/hcl-anatomy.md): blocks, arguments, and expressions.

**Part 2 — Infrastructure as Code Concepts**

- [**What Is Infrastructure as Code?**](docs/iac-concepts/what-is-iac.md): defining infrastructure in files instead of clicks.
- [**Benefits of Infrastructure as Code**](docs/iac-concepts/benefits-of-iac.md): what writing it down buys you.
- [**Exercise: Creating Infrastructure Manually**](docs/iac-concepts/exercise-manual.md): build a small network by hand in the Console.
- [**Exercise: Creating Infrastructure with Terraform**](docs/iac-concepts/exercise-terraform.md): the same network as Terraform code, a first look, and how it compares.
- [**Why Terraform?**](docs/iac-concepts/why-terraform.md): what sets Terraform apart from other IaC tools.
- [**Terraform's Architecture**](docs/iac-concepts/terraform-architecture.md): core, providers, state, and how they talk.
- [**Stages of Provisioning Infrastructure**](docs/iac-concepts/provisioning-stages.md): plan, apply, and destroy: what goes in, what comes out, and what each one changes.
- [**Exercise: Exploring Terraform Stages**](docs/iac-concepts/exercise-stages.md): run each stage yourself, and watch what it reads, changes, and records.

**Part 3 — Terraform's Building Blocks**

- [**Introduction to HCL**](docs/building-blocks/intro-hcl.md): the HashiCorp Configuration Language: blocks, arguments, and expressions.
- [**Terraform Configuration**](docs/building-blocks/terraform-configuration.md): the terraform block, and how a configuration's files fit together.
- [**Exercise: Our First Terraform Project**](docs/building-blocks/exercise-first-project.md): write a configuration from scratch and create its resources.
- [**Exercise: Exploring the Most Common CLI Commands**](docs/building-blocks/exercise-cli.md): the Terraform commands you'll use every day, beyond plan and apply.
- [**Terraform State**](docs/building-blocks/terraform-state.md): what the state file records, and why Terraform needs it.
- [**Demo: Inspecting the State of Our Project**](docs/building-blocks/demo-inspecting-state.md): read a real state file, and the commands that show it.
- [**Backends in Terraform**](docs/building-blocks/backends.md): where state is stored, and why a team stores it remotely.
- [**Exercise: Setting Up a Remote GCS Backend**](docs/building-blocks/exercise-gcs-backend.md): move state into a Cloud Storage bucket, with locking.
- [**Exercise: Partial Backend Configuration**](docs/building-blocks/exercise-partial-backend.md): keep environment-specific backend settings out of the code.
- [**Terraform Providers**](docs/building-blocks/terraform-providers.md): configuring providers, and using more than one.
- [**Exercise: Working with Providers**](docs/building-blocks/exercise-providers.md): provider versions, aliases, and several providers in one configuration.

**Part 4 — Core Language**

- [**Providers & Version Pinning**](docs/core-language/providers.md): what a provider is, version constraints, and the lock file.
- [**Resources & Data Sources**](docs/core-language/resources-and-data-sources.md): manage vs. read.
- [**Variables, Locals & Outputs**](docs/core-language/variables-and-outputs.md): inputs, computed values, and results.
- [**Expressions & Functions**](docs/core-language/expressions.md): `for`, conditionals, and `terraform console`.
- [**Meta-Arguments**](docs/core-language/meta-arguments.md): `count`, `for_each`, `depends_on`, `lifecycle`, `-replace`, and provisioners.

**Part 5 — GCP & State**

- [**Connecting to GCP**](docs/state/google-provider.md): credentials, roles, a sandbox project with a budget alert, and your first bucket.
- [**State & Drift**](docs/state/state-basics.md): what state is and how to inspect it.
- [**Remote Backend on GCS**](docs/state/remote-backend.md): shared state with locking.
- [**Refactoring: moved, import, removed**](docs/state/refactoring.md): change addresses without destroying anything.

**Part 6 — GCP Foundations**

- [**Projects & APIs**](docs/gcp-foundations/projects-and-apis.md): enabling services and labeling everything.
- [**IAM & Service Accounts**](docs/gcp-foundations/iam.md): least privilege, and the authoritative-binding trap.
- [**Secret Manager & Sensitive Values**](docs/gcp-foundations/secrets.md): secrets, and why state is sensitive.

**Part 7 — GCP Services**

- [**Networking**](docs/gcp-services/networking.md): VPC, secondary ranges, Cloud NAT, and firewall rules.
- [**Cloud Storage**](docs/gcp-services/cloud-storage.md): locations, storage classes, lifecycle rules, and `gcloud storage`.
- [**Compute Engine**](docs/gcp-services/compute-engine.md): a web server VM with a service account, a startup script, and IAP SSH.
- [**Cloud Run**](docs/gcp-services/cloud-run.md): a public container service that scales to zero, and its revisions.
- [**Cloud Functions**](docs/gcp-services/cloud-functions.md): deploy source code, redeploy on change, and run on file uploads.
- [**BigQuery**](docs/gcp-services/bigquery.md): datasets, tables, and views as code, and the schema change that deletes rows.

**Part 8 — Modules & Environments**

- [**Writing Modules**](docs/modules/writing-modules.md): reusable units with a clean interface.
- [**Using Registry Modules**](docs/modules/registry-modules.md): `terraform-google-modules`, pinned and understood.
- [**Environments**](docs/modules/environments.md): dev and prod without copy-paste drift.

**Part 9 — Kubernetes & AI Infra on GCP**

- [**GKE Cluster**](docs/ai-infra/gke-cluster.md): Autopilot vs. Standard, private clusters, and release channels.
- [**GPU Node Pools**](docs/ai-infra/gpu-node-pools.md): taints, drivers, Spot, scale-to-zero, and quotas.
- [**Workload Identity Federation for GKE**](docs/ai-infra/workload-identity.md): Pods that reach GCP with no keys.
- [**Model Storage & Artifact Registry**](docs/ai-infra/model-storage.md): where weights and images live.
- [**Kubernetes & Helm Providers**](docs/ai-infra/kubernetes-and-helm.md): deploy onto GKE, and the two-stage apply problem.

**Part 10 — Team Workflow**

- [**Testing & Code Quality**](docs/team-workflow/testing-and-quality.md): `fmt`, `validate`, tflint, and `terraform test`.
- [**Security Scanning**](docs/team-workflow/security-scanning.md): Trivy and Checkov before apply.
- [**CI/CD with GitHub Actions**](docs/team-workflow/ci-cd.md): keyless auth, plan on PR, apply on merge.


## Checking the examples

Every example is checked on each push by [`.github/workflows/ci.yml`](.github/workflows/ci.yml), with no cloud credentials: `terraform fmt`, `init -backend=false` and `validate` for every configuration and module, `terraform test` for the modules with tests, tflint with the google ruleset, actionlint for the workflows, and a link check for the docs. [Renovate](renovate.json) keeps provider, module, chart, action, and vLLM versions current. To run the same checks locally:

```bash
terraform fmt -check -recursive examples
tflint --init && tflint --recursive --config "$PWD/.tflint.hcl" --chdir=examples
python3 scripts/check-links.py README.md docs/*/*.md
```

## License

[MIT](LICENSE)
