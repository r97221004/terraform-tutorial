# Exercise: Partial Backend Configuration

> Leave the `backend` block empty, pass its settings at `init` time from a file and from the command line, and switch the same code between a dev and a prod state.

---

In [Exercise: Setting Up a Remote GCS Backend](exercise-gcs-backend.md) you had to edit the code to put in your own bucket name, because a backend can't use variables. That's awkward for anything shared: the bucket differs between projects, the prefix differs between environments, and nobody wants a copy of the code for each.

A **partial configuration** solves it. The `backend` block in the code says which backend to use, but leaves some or all of its settings out, and you supply them when you run `terraform init`.

## Before you start

You need the state bucket from [Exercise: Setting Up a Remote GCS Backend](exercise-gcs-backend.md#1-create-the-state-bucket), and `TF_VAR_project_id` set.

The code is in [`examples/building-blocks/partial-backend/`](../../examples/building-blocks/partial-backend/): the first project's files again, with a backend block that has nothing in it.

## 1. Leave the block empty

```hcl
terraform {
  ...
  backend "gcs" {}
}
```

The block still matters: it says this configuration's state goes to Cloud Storage. Only the settings are missing.

It doesn't have to be all or nothing. You could keep the settings that never change in the block, and leave out only the rest:

```hcl
backend "gcs" {
  prefix = "building-blocks/partial-backend"
  # bucket comes from: terraform init -backend-config="bucket=..."
}
```

Whatever is in the block and whatever comes from outside are combined. This exercise leaves the block empty, so that every setting comes from outside.

## 2. Put the settings in a file

The settings that differ between environments go in a file per environment. [`dev.gcs.tfbackend`](../../examples/building-blocks/partial-backend/dev.gcs.tfbackend):

```hcl
prefix = "building-blocks/partial-backend/dev"
```

And [`prod.gcs.tfbackend`](../../examples/building-blocks/partial-backend/prod.gcs.tfbackend):

```hcl
prefix = "building-blocks/partial-backend/prod"
```

The contents are just what would otherwise be inside the `backend` block. The name follows the convention `<name>.<backend>.tfbackend`: what it's for, then which backend it configures.

These files hold no project ID, so they're safe to commit. The bucket name, which does contain your project ID, comes from the command line in the next step.

## 3. Initialize with both

`-backend-config` takes either a file or a single `key=value` setting, and you can give it as often as you need:

```bash
cd examples/building-blocks/partial-backend
terraform init \
  -backend-config=dev.gcs.tfbackend \
  -backend-config="bucket=$TF_VAR_project_id-tfstate"
```

```text
Initializing the backend...

Successfully configured the backend "gcs"! Terraform will automatically
use this backend unless the backend configuration changes.
```

The prefix came from the file, the bucket from the command line, and the bucket name from your environment variable: no project ID anywhere in the code.

Forget the bucket, and `init` fails, because there's no bucket to look in:

```text
Error: Failed to get existing workspaces: querying Cloud Storage failed: storage: bucket doesn't exist: googleapi: got HTTP response code 404 with body: Not Found
```

You only pass the settings to `init`. It saves the combined result in `.terraform/terraform.tfstate`, the file that records the backend, and every later command reads it from there:

```json
"config": {
  "bucket": "tf-tutorial-3fa9c1-tfstate",
  "prefix": "building-blocks/partial-backend/dev",
  ...
}
```

That's also why you should never pass a secret, such as an access key for another backend, with `-backend-config`: it ends up saved in that file in plain text. On Google Cloud you don't need to, because the `gcs` backend uses your Application Default Credentials.

## 4. Plan to a file, and apply it

For practice, save the plan to a file this time, as in [Exercise: Exploring the Most Common CLI Commands](exercise-cli.md):

```bash
terraform plan -out=dev.tfplan
```

```text
Plan: 2 to add, 0 to change, 0 to destroy.
...
Saved the plan to: dev.tfplan
```

```bash
terraform apply dev.tfplan
```

```text
Acquiring state lock. This may take a few moments...
random_id.bucket_suffix: Creating...
random_id.bucket_suffix: Creation complete after 0s [id=pW9Dkvi7]
google_storage_bucket.example_bucket: Creating...
google_storage_bucket.example_bucket: Creation complete after 3s [id=example-bucket-a56f4392f8bb]
Releasing state lock. This may take a few moments...

Apply complete! Resources: 2 added, 0 changed, 0 destroyed.

Outputs:

bucket_name = "example-bucket-a56f4392f8bb"
```

Applying a saved plan doesn't ask again: Terraform takes running it as your approval, since you reviewed the plan when you saved it. The state went where the dev file said:

```bash
gcloud storage ls -r "gs://$TF_VAR_project_id-tfstate/building-blocks/partial-backend/"
```

```text
gs://tf-tutorial-3fa9c1-tfstate/building-blocks/partial-backend/:

gs://tf-tutorial-3fa9c1-tfstate/building-blocks/partial-backend/dev/:
gs://tf-tutorial-3fa9c1-tfstate/building-blocks/partial-backend/dev/default.tfstate
```

> **There are no folders.** Cloud Storage keeps every object in one flat list. `building-blocks/partial-backend/dev/default.tfstate` is simply the object's name, and the console and `gcloud` show the parts between slashes as folders to make long lists easier to read.

## 5. Switch to prod

Now point the same code at prod: initialize with the prod file instead.

```bash
terraform init \
  -backend-config=prod.gcs.tfbackend \
  -backend-config="bucket=$TF_VAR_project_id-tfstate"
```

It stops with the same `Backend configuration changed` error you saw in [Backends in Terraform](backends.md#try-it-change-a-backend), asking you to choose between `-migrate-state` and `-reconfigure`. This time the right answer is **`-reconfigure`**. `-migrate-state` would copy dev's state into prod, and prod would then believe it manages dev's bucket: its next apply could change or destroy dev's resources. Dev and prod are meant to be two separate states, so you don't want to bring anything along:

```bash
terraform init -reconfigure \
  -backend-config=prod.gcs.tfbackend \
  -backend-config="bucket=$TF_VAR_project_id-tfstate"
```

`terraform state list` prints nothing: prod has no resources yet. And the plan wants to create everything:

```text
  # google_storage_bucket.example_bucket will be created
  ...
  # random_id.bucket_suffix will be created
  ...
Plan: 2 to add, 0 to change, 0 to destroy.
```

That's one set of code, two independent states. Don't apply it; this exercise only needs to see it. The bucket now holds an empty `prod/default.tfstate` next to dev's, created by `init`.

Switching one working directory back and forth like this is easy to get wrong on your laptop: forget which environment you last initialized, and your next apply goes to the wrong one. It suits automation better. A CI/CD pipeline starts from a clean checkout every run, so it always runs `init`, and passes the backend file for the environment it's deploying. [Environments](../modules/environments.md) in Part 10 shows how to lay out code when you deploy several environments by hand.

## Best practices

- **Keep the `backend` block in the code, and only the settings outside.** The block says which backend the configuration uses; that shouldn't change between environments.
- **Use one `<env>.<backend>.tfbackend` file per environment**, committed, for the settings that differ between them.
- **Pass project-specific values with `-backend-config="key=value"`**, from environment variables, so no project ID ends up in the code.
- **Use `-reconfigure`, not `-migrate-state`, to switch between environments.** Migrating copies one environment's state into the other.
- **Never pass secrets with `-backend-config`.** They're saved in plain text in `.terraform/`.

## Clean up

Switch back to dev, and destroy what you created there:

```bash
terraform init -reconfigure \
  -backend-config=dev.gcs.tfbackend \
  -backend-config="bucket=$TF_VAR_project_id-tfstate"
terraform destroy -auto-approve
```

```text
Destroy complete! Resources: 2 destroyed.
```

`-auto-approve` skips the confirmation. It's reasonable here, because you know exactly what this state holds; don't make a habit of it for anything you haven't just checked.

Then delete this exercise's state objects, every version of them, and the local working files:

```bash
gcloud storage rm --all-versions "gs://$TF_VAR_project_id-tfstate/building-blocks/partial-backend/**"
rm -rf .terraform dev.tfplan
```

If you're done with the state bucket, delete it with everything in it:

```bash
gcloud storage rm -r "gs://$TF_VAR_project_id-tfstate"
```

---

[← Exercise: Setting Up a Remote GCS Backend](exercise-gcs-backend.md) · [↑ Contents](../../README.md) · [Terraform Providers →](terraform-providers.md)
