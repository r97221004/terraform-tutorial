# Exercise: Exploring the Most Common CLI Commands

> Run the project from the last exercise through the commands you'll use every day: `init`, `fmt`, `validate`, `plan`, `apply`, `show`, `state list`, `output`, and `destroy`, and read a plan that updates in place or replaces.

---

[The last exercise](exercise-first-project.md) wrote a configuration: a random suffix and a Cloud Storage bucket. This one runs it, one command at a time, and looks at what each command is for and where it falls short. By the end you'll have created the bucket, inspected it, and destroyed it again.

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
    init["⚙️ init<br/>download providers"]
    fmt["🧹 fmt<br/>tidy the files"]
    val["✅ validate<br/>check the code"]
    plan["📋 plan<br/>preview changes"]
    apply["🚀 apply<br/>make them"]
    look["🔍 show · state list · output<br/>inspect the result"]
    destroy["🧨 destroy<br/>remove it all"]

    init --> fmt --> val --> plan --> apply --> look --> destroy

    classDef ctrl fill:#0F172A,stroke:#2563EB,stroke-width:2px,color:#FFFFFF
    classDef eng fill:#7B42BC,stroke:#4C1D95,stroke-width:3px,color:#FFFFFF
    classDef tgt fill:#0F172A,stroke:#16A34A,stroke-width:2px,color:#FFFFFF
    class init,fmt,val ctrl
    class plan,apply,destroy eng
    class look tgt
```

## Before you start

- The `first-project` directory from [Exercise: Our First Terraform Project](exercise-first-project.md), or a copy of [`examples/building-blocks/first-project/`](../../examples/building-blocks/first-project/).
- GCP credentials, set up in [Exercise: Exploring Terraform Stages](../iac-concepts/exercise-stages.md#before-you-start) with `gcloud auth application-default login`. Terraform finds them on its own, so they never appear in a `.tf` file.
- Your project ID, for the `project_id` variable, and the Cloud Storage API enabled:

```bash
cd first-project
export TF_VAR_project_id="$(gcloud config get-value project)"
gcloud services enable storage.googleapis.com
```

The bucket exists for a few minutes and holds nothing, so it costs practically nothing.

## Which files Terraform reads

Terraform reads every `.tf` file **in the current directory** and treats them as one configuration. Files don't import each other: `main.tf` uses `var.project_id` from `variables.tf` without any `include` or `import`.

It doesn't look in subdirectories. If you moved `main.tf` into a folder called `storage/`, Terraform would no longer see the bucket. `outputs.tf`, still in the directory, would refer to a resource that doesn't exist, and every command would stop with:

```text
Error: Reference to undeclared resource

  on outputs.tf line 2, in output "bucket_name":
   2:   value = google_storage_bucket.example_bucket.name

A managed resource "google_storage_bucket" "example_bucket" has not been
declared in the root module.
```

To Terraform, a subdirectory is a separate configuration, or a [module](../modules/writing-modules.md). Keep a configuration's files side by side, and split them by topic, such as `storage.tf` or `network.tf`, when one file grows too long.

## `terraform init`: prepare the directory

```bash
terraform init
```

`init` downloads the providers named in `required_providers` into a hidden `.terraform` directory, and sets up the backend. You saw its output in [the last exercise](exercise-first-project.md#step-6-check-it). Run it again whenever you add or change a provider, a module, or the backend; other commands tell you when it's needed.

## `terraform fmt`: tidy the files

`fmt` rewrites `.tf` files in the standard style: two-space indents, and the `=` signs of neighboring arguments lined up. Mess up `main.tf` a little:

```hcl
# Bucket names are global across all of Google Cloud, so add a random suffix.
resource "random_id" "bucket_suffix" {
byte_length = 6
}

resource "google_storage_bucket" "example_bucket" {
  name = "example-bucket-${random_id.bucket_suffix.hex}"
  location                    = "US-CENTRAL1"
    uniform_bucket_level_access = true
}
```

and run it with `-diff`, which shows what it changes:

```bash
terraform fmt -diff
```

```diff
main.tf
--- old/main.tf
+++ new/main.tf
@@ -1,10 +1,10 @@
 # Bucket names are global across all of Google Cloud, so add a random suffix.
 resource "random_id" "bucket_suffix" {
-byte_length = 6
+  byte_length = 6
 }
 
 resource "google_storage_bucket" "example_bucket" {
-  name = "example-bucket-${random_id.bucket_suffix.hex}"
+  name                        = "example-bucket-${random_id.bucket_suffix.hex}"
   location                    = "US-CENTRAL1"
-    uniform_bucket_level_access = true
+  uniform_bucket_level_access = true
 }
```

`-diff` doesn't only show the changes; it makes them, like plain `terraform fmt`. Run it again and it prints nothing, because nothing is left to fix. Two more options:

| Command | Does |
|---|---|
| `terraform fmt` | formats the files in this directory and lists the ones it changed |
| `terraform fmt -recursive` | also formats every subdirectory, for a repository with many configurations |
| `terraform fmt -check` | changes nothing; lists unformatted files and exits with an error code (3) if there are any. CI uses it |

## `terraform validate`: check the code

```bash
terraform validate
```

```text
Success! The configuration is valid.
```

`validate` checks the configuration on your machine, without contacting GCP: is the syntax right, does every reference point at something declared, does every resource have its required arguments, with the right types. It's a quick sanity check. It's **not** a guarantee that the configuration will deploy, because most of what can go wrong is only checked by Google Cloud itself.

Try it: change the bucket's `location` to `"US-CENTRAL9"`, a region that doesn't exist. `validate` still says `Success!`, because to Terraform it's just a string. Only Google Cloud knows it's wrong, and it says so during `apply`:

```text
random_id.bucket_suffix: Creating...
random_id.bucket_suffix: Creation complete after 0s [id=tqvCWfrJ]
google_storage_bucket.example_bucket: Creating...

Error: googleapi: Error 400: The specified location constraint is not valid., invalid

  with google_storage_bucket.example_bucket,
  on main.tf line 6, in resource "google_storage_bucket" "example_bucket":
   6: resource "google_storage_bucket" "example_bucket" {
```

The suffix was created before the bucket failed, and it stays: a failed apply isn't rolled back, as [Stages of Provisioning Infrastructure](../iac-concepts/provisioning-stages.md) explained. The same goes for an invalid CIDR range on a subnet, or a machine type that doesn't exist in a zone. If you tried this, change the location back to `"US-CENTRAL1"` before going on; the next `apply` creates the bucket and keeps the suffix.

## `terraform plan`: preview the changes

```bash
terraform plan
```

```text
Terraform will perform the following actions:

  # google_storage_bucket.example_bucket will be created
  + resource "google_storage_bucket" "example_bucket" {
      + deletion_policy             = "DELETE"
      + effective_labels            = {
          + "goog-terraform-provisioned" = "true"
        }
      + force_destroy               = false
      + id                          = (known after apply)
      + location                    = "US-CENTRAL1"
      + name                        = (known after apply)
      + project                     = (known after apply)
      ...
      + storage_class               = "STANDARD"
      + uniform_bucket_level_access = true
      + url                         = (known after apply)
    }

  # random_id.bucket_suffix will be created
  + resource "random_id" "bucket_suffix" {
      + b64_std     = (known after apply)
      + b64_url     = (known after apply)
      + byte_length = 6
      + dec         = (known after apply)
      + hex         = (known after apply)
      + id          = (known after apply)
    }

Plan: 2 to add, 0 to change, 0 to destroy.

Changes to Outputs:
  + bucket_name = (known after apply)
```

Two resources to create, and one new output. A few things to notice:

- **`(known after apply)`**: the bucket's `name` depends on the suffix, which doesn't exist yet, so Terraform can't show it.
- **More arguments than you wrote**: `storage_class` and `force_destroy` are defaults the provider fills in. The `goog-terraform-provisioned` label is one the google provider adds to every resource it creates that takes labels, so you can tell in the Console which resources Terraform made.
- If you tried the `US-CENTRAL9` step, the suffix is already in state, so your plan only creates the bucket: `Plan: 1 to add`, and the apply below shows `1 added`.

### Save the plan with `-out`

```bash
terraform plan -out=myplan
```

```text
Saved the plan to: myplan

To perform exactly these actions, run the following command to apply:
    terraform apply "myplan"
```

`myplan` is a binary file, a zip archive meant for Terraform, not for reading. To read it, ask Terraform:

```bash
terraform show myplan
```

This prints the same plan as above. Saved plans are useful when someone reviews a plan before it's applied, or to keep a record of exactly what a deployment was going to do.

## `terraform apply`: make the changes

Without a plan file, `apply` makes a fresh plan, prints it, and asks before doing anything:

```text
Do you want to perform these actions?
  Terraform will perform the actions described above.
  Only 'yes' will be accepted to approve.

  Enter a value:
```

Try it with `terraform apply`, and answer `no`: anything but `yes` cancels. You'll apply the saved plan instead. If you answer `yes` by mistake, the bucket is created and `myplan` is out of date, so Terraform refuses to apply it; skip ahead to [inspecting what you built](#inspecting-what-you-built).

With a plan file, `apply` **doesn't ask**: it applies exactly that plan, at once:

```bash
terraform apply myplan
```

```text
random_id.bucket_suffix: Creating...
random_id.bucket_suffix: Creation complete after 0s [id=OBViUUSl]
google_storage_bucket.example_bucket: Creating...
google_storage_bucket.example_bucket: Creation complete after 5s [id=example-bucket-3815625144a5]

Apply complete! Resources: 2 added, 0 changed, 0 destroyed.

Outputs:

bucket_name = "example-bucket-3815625144a5"
```

The approval happened when you read the saved plan, so check it before you apply it. Notice the order, too: the suffix first, then the bucket that uses it. Your bucket name has a different suffix.

## Inspecting what you built

Three commands read the result back, from **state**, the record Terraform keeps of what it created:

### `terraform state list`: what Terraform manages

```bash
terraform state list
```

```text
google_storage_bucket.example_bucket
random_id.bucket_suffix
```

One line per resource. This is the quickest answer to "what does this configuration manage?", and the one to reach for first.

### `terraform show`: everything about it

```bash
terraform show
```

```text
# google_storage_bucket.example_bucket:
resource "google_storage_bucket" "example_bucket" {
    default_event_based_hold    = false
    deletion_policy             = "DELETE"
    ...
    location                    = "US-CENTRAL1"
    name                        = "example-bucket-3815625144a5"
    project                     = "tf-tutorial-3fa9c1"
    project_number              = 123456789012
    public_access_prevention    = "inherited"
    self_link                   = "https://www.googleapis.com/storage/v1/b/example-bucket-3815625144a5"
    storage_class               = "STANDARD"
    time_created                = "2026-12-18T05:52:32.927Z"
    uniform_bucket_level_access = true
    url                         = "gs://example-bucket-3815625144a5"

    soft_delete_policy {
        effective_time             = "2026-12-18T05:52:32.927Z"
        retention_duration_seconds = 604800
    }
    ...
}

# random_id.bucket_suffix:
resource "random_id" "bucket_suffix" {
    b64_std     = "OBViUUSl"
    b64_url     = "OBViUUSl"
    byte_length = 6
    dec         = "61664494961829"
    hex         = "3815625144a5"
    id          = "OBViUUSl"
}
```

Every attribute of every resource, including the many you didn't set: Google Cloud filled them in with defaults, such as a seven-day `soft_delete_policy`, and Terraform recorded them. That's useful when you need one detail, but for a real project it's pages long. Use `state list` to find a resource, and [`terraform state show`](demo-inspecting-state.md) to look at just one.

The `random_id` shows all four forms of the same 6 bytes. The bucket name used `hex`.

### `terraform output`: just the outputs

```bash
terraform output
terraform output -raw bucket_name
```

```text
bucket_name = "example-bucket-3815625144a5"
example-bucket-3815625144a5
```

`-raw` prints the bare value, without quotes, for use in scripts: `gcloud storage ls "gs://$(terraform output -raw bucket_name)"`.

## Change something

A plan shows more than creates and deletes. Change the bucket and see what Terraform would do about it. Each change shows a different one of [the four symbols](../iac-concepts/provisioning-stages.md#the-four-symbols).

### An update in place: `~`

Add labels to the bucket in `main.tf`:

```hcl
resource "google_storage_bucket" "example_bucket" {
  name                        = "example-bucket-${random_id.bucket_suffix.hex}"
  location                    = "US-CENTRAL1"
  uniform_bucket_level_access = true

  labels = {
    env = "dev"
  }
}
```

```bash
terraform plan
```

```text
  # google_storage_bucket.example_bucket will be updated in-place
  ~ resource "google_storage_bucket" "example_bucket" {
      ~ effective_labels            = {
          + "env"                        = "dev"
            # (1 unchanged element hidden)
        }
        id                          = "example-bucket-3815625144a5"
      ~ labels                      = {
          + "env" = "dev"
        }
        name                        = "example-bucket-3815625144a5"
      ~ terraform_labels            = {
          + "env"                        = "dev"
            # (1 unchanged element hidden)
        }
        # (15 unchanged attributes hidden)

        # (2 unchanged blocks hidden)
    }

Plan: 0 to add, 1 to change, 0 to destroy.
```

Labels can change on a live bucket, so the plan says **`~` update in place**: the same bucket, with one setting changed. Lines marked `~` inside show the old and new values; `+` inside a map is a new entry. `effective_labels` and `terraform_labels` change too, because they're the provider's view of all the labels, including its own `goog-terraform-provisioned`. Apply it:

```bash
terraform apply
```

```text
google_storage_bucket.example_bucket: Modifying... [id=example-bucket-3815625144a5]
google_storage_bucket.example_bucket: Modifications complete after 2s [id=example-bucket-3815625144a5]

Apply complete! Resources: 0 added, 1 changed, 0 destroyed.
```

### A replacement: `-/+`

Now change the bucket's `location` from `"US-CENTRAL1"` to `"US-EAST1"`, and plan, **without applying**:

```text
  # google_storage_bucket.example_bucket must be replaced
-/+ resource "google_storage_bucket" "example_bucket" {
      ~ id                          = "example-bucket-3815625144a5" -> (known after apply)
      ~ location                    = "US-CENTRAL1" -> "US-EAST1" # forces replacement
        name                        = "example-bucket-3815625144a5"
      ...
      ~ url                         = "gs://example-bucket-3815625144a5" -> (known after apply)
        # (7 unchanged attributes hidden)
      ...
    }

Plan: 1 to add, 0 to change, 1 to destroy.
```

A bucket can't move to another location, so the only way to give it a new one is to delete it and create another: **`-/+` must be replaced**. `# forces replacement` marks the argument responsible. The summary counts it as one add and one destroy, not a change.

For this empty bucket, that would be harmless. For a bucket holding model weights, the same one-word edit means deleting every object in it. The plan is the only place that tells you, which is why you read every plan before you approve it. Put the location back to `"US-CENTRAL1"`, and keep the labels.

## `terraform destroy`: remove it all

Preview what a destroy would do with `plan -destroy`:

```bash
terraform plan -destroy
```

```text
Plan: 0 to add, 0 to change, 2 to destroy.

Changes to Outputs:
  - bucket_name = "example-bucket-3815625144a5" -> null
```

Then destroy, which asks first, with a sterner warning than `apply`:

```bash
terraform apply -destroy
```

```text
Do you really want to destroy all resources?
  Terraform will destroy all your managed infrastructure, as shown above.
  There is no undo. Only 'yes' will be accepted to confirm.

  Enter a value:
```

`terraform destroy` is a shorter name for the same command; the only difference is that it ends with `Destroy complete!` instead of `Apply complete!`. To skip the question, add `-auto-approve`, which works with any `apply`, with or without `-destroy`:

```bash
terraform apply -destroy -auto-approve
```

```text
google_storage_bucket.example_bucket: Destroying... [id=example-bucket-3815625144a5]
google_storage_bucket.example_bucket: Destruction complete after 4s
random_id.bucket_suffix: Destroying... [id=OBViUUSl]
random_id.bucket_suffix: Destruction complete after 0s

Apply complete! Resources: 0 added, 0 changed, 2 destroyed.
```

The order is reversed: the bucket goes first, then the suffix it depended on. `-auto-approve` is for scripts and CI, where nobody is there to type `yes`; at your own terminal, read the plan and answer it yourself.

Check that nothing is left:

```bash
terraform state list
```

It prints nothing: Terraform no longer manages anything here.

## `-help`: when you're not sure

Every command explains itself. `terraform -help` lists the commands:

```text
Main commands:
  init          Prepare your working directory for other commands
  validate      Check whether the configuration is valid
  plan          Show changes required by the current configuration
  apply         Create or update infrastructure
  destroy       Destroy previously-created infrastructure

All other commands:
  ...
```

and `-help` after a command lists all of its options:

```bash
terraform apply -help
```

```text
Usage: terraform [global options] apply [options] [PLAN]

  Creates or updates infrastructure according to Terraform configuration
  files in the current directory.
  ...
Options:

  -auto-approve          Skip interactive approval of plan before applying.
  ...
```

It's the quickest way to find an option, and it always matches the Terraform version you have.

## The commands at a glance

| Command | Does | Contacts GCP, with state on your disk |
|---|---|---|
| `terraform init` | downloads providers, sets up the backend | no |
| `terraform fmt` | formats the files | no |
| `terraform validate` | checks the code | no |
| `terraform plan` | previews changes; `-out=FILE` saves them, `-destroy` previews a destroy | yes, reads |
| `terraform apply` | makes the changes, after asking; with a plan file, without asking | yes |
| `terraform show` | prints the state, or a saved plan | no |
| `terraform state list` | lists the resources in state | no |
| `terraform output` | prints the outputs | no |
| `terraform apply -destroy` | removes everything, after asking | yes |

The commands marked "no" only read local files. `init` downloads from the Terraform Registry, not from GCP. With the remote backend later in this part, state itself lives in a bucket, so reading state means reading that bucket.

## Best practices

- **Run `fmt` and `validate` before every plan**, and `fmt -check` in CI.
- **Don't treat `validate` as proof**: only `plan` and `apply` talk to Google Cloud.
- **Read the plan, every time.** Save it with `-out` when someone else reviews it, and apply that file, so what's applied is exactly what was reviewed.
- **Use `-auto-approve` only where nobody can answer**, such as CI.
- **Reach for `state list` before `show`.**
- **Destroy what you made at the end of every exercise.** It's easy to forget something running in the cloud, and with Terraform, cleaning up is one command.

## Clean up

If you haven't destroyed the bucket yet, do it now, and delete the plan file, which is out of date anyway:

```bash
terraform apply -destroy
rm myplan
```

Keep the directory if you like; nothing in it costs anything.

---

[← Exercise: Our First Terraform Project](exercise-first-project.md) · [↑ Contents](../../README.md) · [Terraform State →](terraform-state.md)
