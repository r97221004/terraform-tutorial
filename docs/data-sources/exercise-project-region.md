# Exercise: Fetching Project and Region Information

> Find out which account, project, and region Terraform is working with, and use the answer instead of writing it by hand.

---

Data sources can also tell you about your own setup: who is running Terraform, and where. That's useful when a value you need contains your project's details, because then the code works in any project without changes.

## Your task

Write a configuration that creates nothing, and outputs:

1. The **email** of the account that runs Terraform.
2. The **name** and the **number** of the project.
3. The **region** that the provider is set to.
4. The email of the project's **default Compute Engine service account**. It always has the form `PROJECT_NUMBER-compute@developer.gserviceaccount.com`.

You need these three data sources:

- [`google_client_openid_userinfo`](https://registry.terraform.io/providers/hashicorp/google/latest/docs/data-sources/client_openid_userinfo)
- [`google_project`](https://registry.terraform.io/providers/hashicorp/google/latest/docs/data-sources/project)
- [`google_client_config`](https://registry.terraform.io/providers/hashicorp/google/latest/docs/data-sources/client_config)

On each page, **Argument Reference** lists what you can write inside the block, and **Attributes Reference** what you get back.

Try it in a new directory before you read on. The solution is in [`examples/data-sources/exercise-project-region/`](../../examples/data-sources/exercise-project-region/).

## Before you start

Reading a project needs the Cloud Resource Manager API. It's free:

```bash
gcloud services enable cloudresourcemanager.googleapis.com
```

## Step 1: Ask who and where

Use the same `versions.tf`, `providers.tf`, and `variables.tf` as in [the last exercise](exercise-image.md#step-1-find-the-image). Then, in `main.tf`:

```hcl
# Who is running Terraform?
data "google_client_openid_userinfo" "current" {}

# Which project is it working in? Without arguments, the provider's own.
data "google_project" "current" {}

# Which region is the provider set to?
# This one also holds an access token: never output all of it.
data "google_client_config" "current" {}
```

All three blocks are empty. There's nothing to search for: each one describes the setup you're using right now. That's also why they're called `current`.

## Step 2: Output the answers

In `outputs.tf`:

```hcl
output "user" {
  value = data.google_client_openid_userinfo.current.email
}

output "project_name" {
  value = data.google_project.current.name
}

output "project_number" {
  value = data.google_project.current.number
}

output "region" {
  value = data.google_client_config.current.region
}

output "compute_service_account" {
  description = "The service account that VMs created in the Console use by default."
  value       = "${data.google_project.current.number}-compute@developer.gserviceaccount.com"
}
```

```bash
terraform init
terraform plan
```

```text
Changes to Outputs:
  + compute_service_account = "123456789012-compute@developer.gserviceaccount.com"
  + project_name            = "Terraform Tutorial"
  + project_number          = "123456789012"
  + region                  = "us-central1"
  + user                    = "alice@example.com"
```

The last task is the most common reason to read the project. Google Cloud uses the project's **number** in the names of many service accounts, and you need those names to give them permissions. You never had to look the number up, and in another project, the same code gives that project's answer.

The service account here is only an example of such a name. Google Cloud creates it when you turn on the Compute Engine API, and VMs you create in the Console use it by default. For your own VMs, [create a separate one](../gcp-foundations/iam.md#service-accounts-one-per-workload), because this one often has far more access than a VM needs.

`user` is useful when something goes wrong. If you get a permission error, check here first that Terraform is using the account you think it is.

Stop at the plan. You've seen every answer, and the next section shows why not to apply this one.

## Careful with `google_client_config`

Besides the region, this data source returns an **access token**, which lets whoever has it act as you for about an hour. Terraform protects you from the most obvious mistake. Try to output all of it:

```hcl
output "config" {
  value = data.google_client_config.current
}
```

```text
Error: Output refers to sensitive values
```

But it can't protect you from this one: after an `apply`, the token is in your **state file**, readable by anyone who can open it. That happens even if you only use the region.

So if your code already has the region in `var.region`, use that. It's the same value, without a token. Take out the `config` output again before you go on.

## Asking about another region

None of the three pages lists an argument called `provider`, but you can still use it. It's a [meta-argument](../resources/intro-meta-arguments.md): it belongs to Terraform, so it works in data sources too. With a [second provider configuration](../building-blocks/exercise-providers.md#2-two-configurations-of-one-provider), the same data source gives a different answer:

```hcl
provider "google" {
  alias   = "tokyo"
  project = var.project_id
  region  = "asia-northeast1"
}

data "google_client_config" "tokyo" {
  provider = google.tokyo
}
```

Its `region` is `asia-northeast1`. A data source always answers for the provider that runs it.

## Best practices

- **Don't write project numbers in your code.** Read them with `google_project`.
- **Output only the attributes you need**, never a whole data source.
- **Don't use `google_client_config` for something you already have in a variable.**

## Clean up

There's nothing in Google Cloud to delete. Remove the working files:

```bash
rm -rf .terraform
```

---

[← Exercise: Fetching Image Data](exercise-image.md) · [↑ Contents](../../README.md) · [Exercise: Fetching VPC Data →](exercise-vpc.md)
