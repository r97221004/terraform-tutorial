# Exercise: Creating Infrastructure with Terraform

> The same network as the last chapter, written as one Terraform file: a first look at the code, and how it compares with clicking.

---

In [Exercise: Creating Infrastructure Manually](exercise-manual.md), a VPC with two subnets and Cloud NAT took five screens and about twenty fields. This chapter writes the same network as a Terraform configuration, so you can see what Infrastructure as Code looks like in practice.

This is a **sneak peek**. You'll read the code, not run it yet. Running Terraform against Google Cloud needs the gcloud CLI and credentials, which you'll set up in Part 4. Don't worry if some of the syntax is new: every piece of it gets its own chapter later. For now, notice how much shorter and clearer the code is than the steps it replaces.

## The configuration

The whole network is one file, [`examples/iac-concepts/exercise-terraform/vpc.tf`](../../examples/iac-concepts/exercise-terraform/vpc.tf). Terraform files end in `.tf` and are written in **HCL**, the HashiCorp Configuration Language. Here it is, a block at a time.

### What Terraform needs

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

The `terraform` block says which Terraform version this code needs, and which **providers**. A provider is the plugin that knows how to talk to one platform's API; `hashicorp/google` is the one for Google Cloud. `~> 8.0` means "any 8.x version". [Providers & Version Pinning](../core-language/providers.md) explains both.

### Where to create things

```hcl
provider "google" {
  project = var.project_id
  region  = var.region
}

variable "project_id" {
  description = "The GCP project to create the network in. Set via TF_VAR_project_id."
  type        = string
}

variable "region" {
  description = "Region for both subnets, the Cloud Router, and Cloud NAT."
  type        = string
  default     = "us-central1"
}
```

The `provider` block configures the google provider: which project, and which region by default. In the Console, that was the project picker at the top of the page. The values come from two **variables**, inputs you set when you run Terraform, so the same code works in any project and region. [Variables, Locals & Outputs](../core-language/variables-and-outputs.md) covers them.

### The VPC

```hcl
resource "google_compute_network" "demo_vpc" {
  name                    = "demo-vpc"
  auto_create_subnetworks = false
}
```

Each **resource** block is one thing to create. It has a **type**, `google_compute_network`, which says what it is, and a **local name**, `demo_vpc`, which is how the rest of the code refers to it. `name` is the name it gets in Google Cloud. `auto_create_subnetworks = false` is the Console's **Subnet creation mode: Custom**.

### The two subnets

```hcl
resource "google_compute_subnetwork" "public_subnet" {
  name          = "public-subnet"
  region        = var.region
  network       = google_compute_network.demo_vpc.id
  ip_cidr_range = "10.0.0.0/24"
}

resource "google_compute_subnetwork" "private_subnet" {
  name                     = "private-subnet"
  region                   = var.region
  network                  = google_compute_network.demo_vpc.id
  ip_cidr_range            = "10.0.1.0/24"
  private_ip_google_access = true
}
```

The same fields you filled in on the subnet form: name, region, range, and Private Google Access for the private one.

Look at `network = google_compute_network.demo_vpc.id`. That's a **reference**: "the ID of the VPC this code creates". In the Console, the subnets belonged to the VPC because you created them inside its form. In code, each resource is its own block, and the reference is what ties it to the VPC. You never copy an ID from anywhere: Terraform fills in the real ID once the VPC exists.

### Cloud Router and Cloud NAT

```hcl
resource "google_compute_router" "demo_router" {
  name    = "demo-router"
  region  = var.region
  network = google_compute_network.demo_vpc.id
}

resource "google_compute_router_nat" "demo_nat" {
  name   = "demo-nat"
  region = var.region
  router = google_compute_router.demo_router.name

  nat_ip_allocate_option             = "AUTO_ONLY"
  source_subnetwork_ip_ranges_to_nat = "LIST_OF_SUBNETWORKS"

  subnetwork {
    name                    = google_compute_subnetwork.private_subnet.id
    source_ip_ranges_to_nat = ["ALL_IP_RANGES"]
  }
}
```

The Cloud NAT form, field by field: `AUTO_ONLY` is **Cloud NAT IP addresses: Automatic**, and `LIST_OF_SUBNETWORKS` with one `subnetwork` block is **Source: Custom** with only `private-subnet` selected. The router and the subnet are references again, so there's nothing to keep in sync by hand.

### What isn't there

There's no route in the file. GCP creates the subnet routes and the default route to the internet with the VPC, exactly as you saw on the Routes tab, so there's nothing to write. On AWS, routing is yours to build: making one subnet public alone takes an internet gateway, a route table, and a route table association, and outbound access for the private subnet needs a NAT gateway, an Elastic IP, and a second route table on top.

## The Console steps, as code

| In the Console | In `vpc.tf` |
|---|---|
| Pick the project at the top of the page | `provider "google" { project = … }` |
| VPC networks → Create VPC network, name, Custom mode | `google_compute_network.demo_vpc` |
| New subnet form, twice, inside the VPC form | `google_compute_subnetwork.public_subnet`, `.private_subnet`, each with `network = google_compute_network.demo_vpc.id` |
| Choose `demo-vpc` and `us-central1` again on the Cloud NAT form | references and `var.region`: nothing to choose again |
| Routes tab: check what GCP created | nothing to write |
| Cloud NAT → Create new router | `google_compute_router.demo_router` |
| Cloud NAT form, Custom source, select `private-subnet` | `google_compute_router_nat.demo_nat` |
| Delete in reverse order, by hand | `terraform destroy` |

## Terraform works out the order

You wrote the blocks in reading order, but Terraform doesn't use the order of the file. It reads the references and builds a **dependency graph**: the subnets and the router refer to the VPC, so the VPC comes first; the NAT refers to the router and the private subnet, so it comes last.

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
    vpc["🌐 google_compute_network<br/>demo_vpc"]
    pub["🟢 google_compute_subnetwork<br/>public_subnet"]
    priv["🔒 google_compute_subnetwork<br/>private_subnet"]
    router["🧭 google_compute_router<br/>demo_router"]
    nat["🔁 google_compute_router_nat<br/>demo_nat"]

    vpc --> pub
    vpc --> priv
    vpc --> router
    router --> nat
    priv --> nat

    classDef eng fill:#7B42BC,stroke:#4C1D95,stroke-width:3px,color:#FFFFFF
    classDef tgt fill:#0F172A,stroke:#16A34A,stroke-width:2px,color:#FFFFFF
    class vpc eng
    class pub,priv,router,nat tgt
```

Each arrow means "must exist first". Things with no arrow between them, like the two subnets and the router, Terraform creates at the same time. To delete, it walks the same graph backwards: the NAT first, the VPC last. That's the reverse order you followed by hand in the last chapter's clean up, worked out for you. [Anatomy of HCL](../getting-started/hcl-anatomy.md#references-create-the-dependency-graph) has more on how references become the graph.

## Back to the three questions

The manual exercise ended with three questions. With the code, each has a short answer.

**Your team needs the same network in `europe-west1`. What do you hand them?** This file. They set `region` to `europe-west1` and apply it in their own project. In the same project the names would collide: a VPC name is unique per project, across all regions.

**A teammate turns Private Google Access off by hand. Who notices, and who did it?** The next `terraform plan` shows what changed, and an apply turns it back on. Terraform can't tell you who made a change by hand; GCP's Cloud Audit Logs record that. Changes made through the code don't have this problem: each one is a commit, with an author and a reason.

**How do you delete exactly this, and nothing else?** `terraform destroy`. It removes what this configuration created, in the right order, and nothing else.

## Try it later

You don't need to run this now. Once you've finished [Connecting to GCP](../state/google-provider.md) in Part 4, which installs the gcloud CLI and sets up credentials, come back and try it. First make sure the network from the manual exercise is deleted, because this code uses the same names:

```bash
cd examples/iac-concepts/exercise-terraform
terraform init      # download the google provider
terraform plan      # preview: 5 to add, 0 to change, 0 to destroy
terraform apply     # create it, after you type yes
terraform destroy   # delete it all, after you type yes
```

[Core Workflow](../getting-started/core-workflow.md) in Part 1 already walked through these four commands, on local files.

## Best practices

- **Refer to resources, don't copy their IDs.** References keep values right, and tell Terraform the order.
- **Put what changes between uses in variables**, such as the project and region, and keep everything else in the code.
- **Don't build the same thing by hand and with Terraform.** Two copies with the same names collide, and a resource made by hand is invisible to Terraform.

---

[← Exercise: Creating Infrastructure Manually](exercise-manual.md) · [↑ Contents](../../README.md) · [Why Terraform? →](why-terraform.md)
