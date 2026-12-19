# Backends in Terraform

> Where Terraform keeps its state: the local backend, remote storage such as a Cloud Storage bucket, and HCP Terraform, the rules every backend follows, and what happens when you change one.

---

[Terraform State](terraform-state.md) showed that the state file is Terraform's record of everything it manages, and that it holds secrets in plain text. Where that file lives matters: it has to be somewhere access can be controlled, and somewhere it can't simply disappear. A **backend** decides where.

So far every example used the default, the **local backend**: a `terraform.tfstate` file next to your code. This chapter looks at the other kinds, the rules all backends follow, and what happens when you switch from one to another. The next chapter, [Exercise: Setting Up a Remote GCS Backend](exercise-gcs-backend.md), moves state into a Cloud Storage bucket.

## Three kinds of backend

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
    subgraph local["💻 Local"]
        tf1["🛠️ Terraform"]
        st1["📄 terraform.tfstate<br/>on the same machine"]
        tf1 <-->|"reads and writes"| st1
    end
    subgraph remote["☁️ Remote storage"]
        tf2["🛠️ Terraform"]
        st2[("🪣 Cloud Storage bucket<br/>or S3, Azure Blob, …")]
        tf2 <-->|"reads and writes"| st2
    end
    subgraph hcp["🏢 HCP Terraform"]
        tf3["🛠️ Terraform"]
        st3[("🗂️ HCP Terraform workspace<br/>state, and much more")]
        tf3 <-->|"reads and writes"| st3
    end

    classDef ctrl fill:#0F172A,stroke:#2563EB,stroke-width:2px,color:#FFFFFF
    classDef eng fill:#7B42BC,stroke:#4C1D95,stroke-width:3px,color:#FFFFFF
    classDef tgt fill:#0F172A,stroke:#16A34A,stroke-width:2px,color:#FFFFFF
    class tf1,tf2,tf3 eng
    class st1 ctrl
    class st2,st3 tgt
    style local fill:#000000,stroke:#94A3B8,color:#FFFFFF,fillStyle:solid
    style remote fill:#000000,stroke:#94A3B8,color:#FFFFFF,fillStyle:solid
    style hcp fill:#000000,stroke:#94A3B8,color:#FFFFFF,fillStyle:solid
```

| | Local | Remote storage | HCP Terraform |
|---|---|---|---|
| State is kept | in a file on the machine that runs Terraform | in a storage service, such as a Cloud Storage bucket (`gcs`), Amazon S3 (`s3`), or Azure Blob Storage (`azurerm`) | in an HCP Terraform workspace, hosted by HashiCorp |
| Configured with | nothing, or `backend "local"` | `backend "gcs"`, `backend "s3"`, … | a `cloud` block |
| Shared with a team | no | yes, through the storage service's access control | yes, through HCP Terraform's teams |
| Beyond storing state | nothing | nothing | runs plans and applies on its own machines, policies, a web UI, and more |

**Local** is what you've used so far. As [Terraform State](terraform-state.md#where-state-lives) said, it suits one person learning, not a team. It also has no backup beyond a single `.backup` copy next to the state file: lose the laptop, and the state goes with it.

**Remote storage** keeps the state file in a cloud storage service. It's still just a file, but now it's in one place everyone can reach, protected by the service's access control, and, with versioning turned on, recoverable when something goes wrong. On Google Cloud that's a Cloud Storage bucket, with the `gcs` backend, and it's what this guide uses.

**HCP Terraform**, formerly Terraform Cloud, stands apart. It stores state, but it's a whole service around Terraform: it can run `plan` and `apply` for you, enforce policies, and show runs in a web UI. You connect to it with a `cloud` block rather than a `backend` block, as [Terraform Configuration](terraform-configuration.md#cloud-hcp-terraform) showed. This guide doesn't use it.

## Backends differ

Every remote backend stores state, but they don't all work the same way.

**They take different arguments**, just as different resource types do. A `gcs` backend needs a bucket, and a `prefix` for the folder inside it; an `s3` backend needs a bucket, a `key` for the object, and a region:

```hcl
# Google Cloud Storage
backend "gcs" {
  bucket = "tf-tutorial-3fa9c1-tfstate"
  prefix = "first-project"
}
```

```hcl
# Amazon S3
backend "s3" {
  bucket = "my-terraform-state"
  key    = "first-project/terraform.tfstate"
  region = "eu-west-1"
}
```

Each backend's page in the [Terraform documentation](https://developer.hashicorp.com/terraform/language/backend) lists its arguments.

**They offer different features.** The most important one is [state locking](terraform-state.md#state-locking). The local and `gcs` backends lock the state on their own; others need it turned on, or don't support it at all. Check before you rely on one: a shared backend without locking lets two applies run at once.

## The rules backends follow

1. **One backend per configuration.** A configuration has exactly one backend, so its state lives in exactly one place. That also means a configuration can't have both a `backend` and a `cloud` block.
2. **Only literal values.** Like everything in the `terraform` block, a backend can't use variables, locals, or references to resources and data sources, because `init` reads it before anything else exists. [Terraform Configuration](terraform-configuration.md#only-constants-are-allowed) explains why, and [Exercise: Partial Backend Configuration](exercise-partial-backend.md) shows how to pass settings in from outside instead.
3. **A remote backend also needs credentials, and permission to write.** Terraform reads the state on every run and writes it after every change, and locking means creating and deleting a lock. Read access alone isn't enough. For `gcs`, Terraform uses your Application Default Credentials from [Setting Up Google Cloud](../getting-started/gcp-setup.md#2-credentials-who-terraform-acts-as), and needs a role that can read, create, and delete objects in the bucket, such as **Storage Object User** (`roles/storage.objectUser`). [CI/CD](../team-workflow/ci-cd.md) shows a pipeline that plans with read-only access, by turning locking off for the plan, and applies with a separate identity that can write.
4. **Changing the backend means running `terraform init` again.** Terraform won't plan or apply until you do, as the next section shows.

## Try it: change a backend

The example for this chapter, [`examples/building-blocks/backends/`](../../examples/building-blocks/backends/), uses the local backend, but with the state in a folder of its own:

```hcl
terraform {
  ...
  backend "local" {
    path = "state/terraform.tfstate"
  }
}
```

It creates one `random_pet`, so it needs no cloud account. Initialize it:

```bash
cd examples/building-blocks/backends
terraform init
```

```text
Initializing the backend...

Successfully configured the backend "local"! Terraform will automatically
use this backend unless the backend configuration changes.
```

Then create the pet:

```bash
terraform apply
```

```text
Outputs:

server_name = "national-meerkat"
```

The state is now in `state/terraform.tfstate`. `init` also wrote `.terraform/terraform.tfstate`, which isn't state at all: it records which backend this directory is set up for.

Now change the backend: set `path` to `"new-state/terraform.tfstate"`, and try to plan.

```text
Error: Backend initialization required, please run "terraform init"

Reason: Backend configuration block has changed
...
```

Terraform noticed that the backend in the code no longer matches the one `init` set up, and refuses to go on. Plain `terraform init` doesn't settle it either:

```text
Error: Backend configuration changed

A change in the backend configuration has been detected, which may require
migrating existing state.

If you wish to attempt automatic migration of the state, run "terraform init
-migrate-state".
If you wish to store the current configuration with no changes to the state,
run "terraform init -reconfigure".
```

You have to choose:

| Command | What happens to the state |
|---|---|
| `terraform init -migrate-state` | copied from the old backend to the new one |
| `terraform init -reconfigure` | left behind: Terraform starts from the new backend as it is, empty here |

To keep managing what you built, migrate:

```bash
terraform init -migrate-state
```

```text
Do you want to copy existing state to the new backend?
  Pre-existing state was found while migrating the previous "local" backend to the
  newly configured "local" backend. No existing state was found in the newly
  configured "local" backend. Do you want to copy this state to the new "local"
  backend? Enter "yes" to copy and "no" to start with an empty state.

  Enter a value: yes

Successfully configured the backend "local"! Terraform will automatically
use this backend unless the backend configuration changes.
```

`terraform state list` still shows `random_pet.server`, and `terraform plan` finds no changes. Note that the state was **copied**, not moved: `state/terraform.tfstate` is still there. Delete it once you're sure the new one works, so nobody uses the old copy by mistake.

Had you chosen `-reconfigure` instead, the new backend would start empty. `terraform state list` would find nothing, and the plan would say `random_pet.server will be created`: Terraform would have forgotten the pet exists. For a random name, that's harmless. For a bucket or a network, the apply would try to create a second one, or fail because the name is taken.

### Migrating real state

Moving state between two real backends, such as from local to `gcs`, works the same way, and usually smoothly. But it's the one time a mistake can lose Terraform's record of everything, so take a copy first:

```bash
terraform state pull > backup.tfstate
```

`state pull` prints the current state, wherever it's stored. If the migration goes wrong, the copy is how you recover. Keep it somewhere safe, and delete it when you're done: it holds every secret the state does.

You'll usually choose a backend when a project starts and rarely touch it again: every change means a migration, and everyone on the team running `init` again.

## Best practices

- **Choose a remote backend with locking from the start for anything more than one person touches**: a Cloud Storage bucket on Google Cloud. Leave the local backend for experiments.
- **Turn on versioning in the state bucket**, so an earlier state can always be recovered.
- **Grant state access narrowly.** Only the people and pipelines that run Terraform need to read the state, because it holds secrets.
- **Take a copy with `terraform state pull` before migrating**, and check the result with `state list` and `plan` before deleting the old one.
- **Use `-reconfigure` only when the new backend already has the right state**, or when you really mean to start fresh; never just to get past the error.

## Clean up

```bash
terraform destroy
```

Then put the backend path back the way it was, and delete the state folders and `.terraform/`, which still records the `new-state/` backend, so the next run starts with a clean `init`:

```bash
git checkout versions.tf
rm -rf state new-state .terraform
```

---

[← Demo: Inspecting the State of Our Project](demo-inspecting-state.md) · [↑ Contents](../../README.md) · [Exercise: Setting Up a Remote GCS Backend →](exercise-gcs-backend.md)
