# Terraform in Practice

<p align="center">
  <img src="docs/images/terraform-logo.svg" width="120" alt="Terraform logo" />
</p>

![Terraform](https://img.shields.io/badge/Terraform-1.11%2B-844FBA?logo=terraform&logoColor=white)
![Cloud](https://img.shields.io/badge/Cloud-Google%20Cloud-4285F4?logo=googlecloud&logoColor=white)
![Focus](https://img.shields.io/badge/Focus-DevOps%20%2B%20AI%20Infra-0F766E)
[![CI](https://github.com/r97221004/terraform-tutorial/actions/workflows/ci.yml/badge.svg)](https://github.com/r97221004/terraform-tutorial/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-green)](LICENSE)

> 🚧 **Placeholder.** The introduction, what you'll learn, prerequisites, and cost notes are being rewritten along with the course. They'll be filled in once all the content is done. Start with [Part 1](docs/getting-started/install-terraform.md).

## Table of Contents

**Part 1 — Getting Started**

- [**Installing Terraform**](docs/getting-started/install-terraform.md): install it from HashiCorp's official repository, and check the version.
- [**Setting Up Google Cloud**](docs/getting-started/gcp-setup.md): install the gcloud CLI, sign in, and create a sandbox project with a budget alert.

**Part 2 — Infrastructure as Code Concepts**

- [**What Is Infrastructure as Code?**](docs/iac-concepts/what-is-iac.md): defining infrastructure in files instead of clicks.
- [**Benefits of Infrastructure as Code**](docs/iac-concepts/benefits-of-iac.md): what writing it down buys you.
- [**Exercise: Creating Infrastructure Manually**](docs/iac-concepts/exercise-manual.md): build a small network by hand in the Console.
- [**Exercise: Creating Infrastructure with Terraform**](docs/iac-concepts/exercise-terraform.md): the same network as Terraform code, a first look, and how it compares.
- [**Why Terraform?**](docs/iac-concepts/why-terraform.md): what sets Terraform apart, where it fits among IaC tools, and where it falls short.
- [**Terraform's Architecture**](docs/iac-concepts/terraform-architecture.md): core, providers, state, and how they talk.
- [**Stages of Provisioning Infrastructure**](docs/iac-concepts/provisioning-stages.md): plan, apply, and destroy: what goes in, what comes out, and what each one changes.
- [**Exercise: Exploring Terraform Stages**](docs/iac-concepts/exercise-stages.md): run each stage yourself, and watch what it reads, changes, and records.

**Part 3 — Terraform's Building Blocks**

- [**Introduction to HCL**](docs/building-blocks/intro-hcl.md): the kinds of block a configuration is made of, and what each one is for.
- [**HCL Syntax**](docs/building-blocks/hcl-syntax.md): how HCL is written: arguments, nested blocks, expressions, templates, types, and comments.
- [**Terraform Configuration**](docs/building-blocks/terraform-configuration.md): the terraform block: required Terraform and provider versions, backend, and version constraints.
- [**Exercise: Our First Terraform Project**](docs/building-blocks/exercise-first-project.md): write a configuration from scratch: two providers, a random suffix, and a bucket.
- [**Exercise: Exploring the Most Common CLI Commands**](docs/building-blocks/exercise-cli.md): run the first project through init, fmt, validate, plan, apply, show, state list, output, and destroy, and read updates and replacements in a plan.
- [**Terraform State**](docs/building-blocks/terraform-state.md): what the state file records, why it holds secrets, drift, and locking.
- [**Demo: Inspecting the State of Our Project**](docs/building-blocks/demo-inspecting-state.md): watch the state, lock, and backup files through plan, apply, and destroy, and read state with commands.
- [**Backends in Terraform**](docs/building-blocks/backends.md): local, remote storage, and HCP Terraform, the rules every backend follows, and migrating state to a new one.
- [**Exercise: Setting Up a Remote GCS Backend**](docs/building-blocks/exercise-gcs-backend.md): create a state bucket, move state into it, watch the lock, and migrate to a new prefix.
- [**Exercise: Partial Backend Configuration**](docs/building-blocks/exercise-partial-backend.md): an empty backend block, settings from a file and the command line, and one set of code with separate dev and prod states.
- [**Terraform Providers**](docs/building-blocks/terraform-providers.md): what providers add, declaring them, configuring them in the root module, and pinning their versions.
- [**Exercise: Working with Providers**](docs/building-blocks/exercise-providers.md): the local name, two configurations of one provider with `alias`, and which provider version is really installed.

**Part 4 — Resources**

- [**Introduction to Resources**](docs/resources/intro-resources.md): what resources are, why each type takes different arguments, how a block is tied to a real object, and local-only resources.
- [**Resource Dependencies**](docs/resources/resource-dependencies.md): how references decide what Terraform creates in parallel and what in order, what happens when a resource fails, and `depends_on` for what a reference can't show.
- [**Introduction to Meta-Arguments**](docs/resources/intro-meta-arguments.md): what `count`, `for_each`, `provider`, `depends_on`, and `lifecycle` are for, and how to control replacing and destroying.

<details>
<summary><strong>🛠️ Project: VPC and VM</strong></summary>

- [**Overview**](docs/resources/project-overview.md): what you'll build, a VPC and a VM serving a web page with NGINX, and the requirements to try it yourself first.
- [**Launching the VPC and Subnet**](docs/resources/project-vpc-subnet.md): set up the project's files, choose good names, and create a custom-mode VPC with one public subnet.
- [**Routing to the Internet**](docs/resources/project-internet-route.md): the routes every VPC gets, replacing the default one with your own, and a setting that only works on create.
- [**Extracting Common Labels**](docs/resources/project-common-labels.md): write shared labels once with `locals`, add a resource's own with `merge`, and when `default_labels` is the better choice.
- [**Launching the VM**](docs/resources/project-vm.md): choose an image, launch a VM with an external IP, and what to check when a running VM doesn't work.
- [**Understanding Firewall Rules**](docs/resources/project-understanding-firewall.md): why the VM can't be reached yet, what a firewall rule says, and how network tags pick the VMs it applies to.
- [**Creating Custom Firewall Rules**](docs/resources/project-custom-firewall.md): allow HTTP and HTTPS to VMs with a network tag, and tell a blocked connection from a VM with no web server running.
- [**Deploying NGINX**](docs/resources/project-nginx.md): install NGINX with a startup script, open the page in a browser, and replace the VM without deleting the old one first.
- [**Wrap-Up and Destroying Resources**](docs/resources/project-wrap-up.md): review what you built, see what Terraform does about changes made by hand, then destroy it all.

</details>

<details>
<summary><strong>🛠️ Project: Static Website</strong></summary>

- [**Overview**](docs/resources/website-overview.md): a public website served straight from a Cloud Storage bucket, and the requirements to try it yourself first.
- [**Creating the Bucket**](docs/resources/website-bucket.md): set up the project, and create a bucket for the website that Terraform can delete even with files in it.
- [**Allowing Public Access**](docs/resources/website-public-access.md): what keeps a bucket private by default, and how to let everyone read this one without letting them list or change its files.
- [**Configuring the Website**](docs/resources/website-configuration.md): set the bucket's main page and error page, test them without buying a domain, and output the website's address.
- [**Uploading Files with Terraform**](docs/resources/website-upload.md): upload the HTML files as objects, update a page without visitors seeing the old one, and destroy it all.

</details>

**Part 5 — Data Sources**

- [**Introduction to Data Sources**](docs/data-sources/intro-data-sources.md): what data sources are, and when to read something instead of creating it.
- [**Exercise: Fetching Image Data**](docs/data-sources/exercise-image.md): look up the newest image for a VM, and keep a newer one from replacing it.
- [**Exercise: Fetching Project and Region Information**](docs/data-sources/exercise-project-region.md): find out which account, project, and region Terraform is working with, and keep access tokens out of state.
- [**Exercise: Fetching VPC Data**](docs/data-sources/exercise-vpc.md): find a network that this configuration didn't create, and launch a VM in it.
- [**Demo: Fetching Zones**](docs/data-sources/demo-zones.md): list the zones of a region, and use them in a configuration.
- [**Exercise: Creating IAM Policies**](docs/data-sources/exercise-iam-policies.md): write an IAM policy with a data source.

**Part 6 — Core Language**

- [**Providers & Version Pinning**](docs/core-language/providers.md): what a provider is, version constraints, and the lock file.
- [**Resources & Data Sources**](docs/core-language/resources-and-data-sources.md): manage vs. read.
- [**Variables, Locals & Outputs**](docs/core-language/variables-and-outputs.md): inputs, computed values, and results.
- [**Expressions & Functions**](docs/core-language/expressions.md): `for`, conditionals, and `terraform console`.
- [**Meta-Arguments**](docs/core-language/meta-arguments.md): `count`, `for_each`, `depends_on`, `lifecycle`, `-replace`, and provisioners.

**Part 7 — State**

- [**State & Drift**](docs/state/state-basics.md): what state is and how to inspect it.
- [**Remote Backend on GCS**](docs/state/remote-backend.md): shared state with locking.
- [**Refactoring: moved, import, removed**](docs/state/refactoring.md): change addresses without destroying anything.

**Part 8 — GCP Foundations**

- [**Projects & APIs**](docs/gcp-foundations/projects-and-apis.md): enabling services and labeling everything.
- [**IAM & Service Accounts**](docs/gcp-foundations/iam.md): least privilege, and the authoritative-binding trap.
- [**Secret Manager & Sensitive Values**](docs/gcp-foundations/secrets.md): secrets, and why state is sensitive.

**Part 9 — GCP Services**

- [**Networking**](docs/gcp-services/networking.md): VPC, secondary ranges, Cloud NAT, and firewall rules.
- [**Cloud Storage**](docs/gcp-services/cloud-storage.md): locations, storage classes, lifecycle rules, and `gcloud storage`.
- [**Compute Engine**](docs/gcp-services/compute-engine.md): a web server VM with a service account, a startup script, and IAP SSH.
- [**Cloud Run**](docs/gcp-services/cloud-run.md): a public container service that scales to zero, and its revisions.
- [**Cloud Functions**](docs/gcp-services/cloud-functions.md): deploy source code, redeploy on change, and run on file uploads.
- [**BigQuery**](docs/gcp-services/bigquery.md): datasets, tables, and views as code, and the schema change that deletes rows.

**Part 10 — Modules & Environments**

- [**Writing Modules**](docs/modules/writing-modules.md): reusable units with a clean interface.
- [**Using Registry Modules**](docs/modules/registry-modules.md): `terraform-google-modules`, pinned and understood.
- [**Environments**](docs/modules/environments.md): dev and prod without copy-paste drift.

**Part 11 — Kubernetes & AI Infra on GCP**

- [**GKE Cluster**](docs/ai-infra/gke-cluster.md): Autopilot vs. Standard, private clusters, and release channels.
- [**GPU Node Pools**](docs/ai-infra/gpu-node-pools.md): taints, drivers, Spot, scale-to-zero, and quotas.
- [**Workload Identity Federation for GKE**](docs/ai-infra/workload-identity.md): Pods that reach GCP with no keys.
- [**Model Storage & Artifact Registry**](docs/ai-infra/model-storage.md): where weights and images live.
- [**Kubernetes & Helm Providers**](docs/ai-infra/kubernetes-and-helm.md): deploy onto GKE, and the two-stage apply problem.

**Part 12 — Team Workflow**

- [**Testing & Code Quality**](docs/team-workflow/testing-and-quality.md): `fmt`, `validate`, tflint, and `terraform test`.
- [**Security Scanning**](docs/team-workflow/security-scanning.md): Trivy and Checkov before apply.
- [**CI/CD with GitHub Actions**](docs/team-workflow/ci-cd.md): keyless auth, plan on PR, apply on merge.
