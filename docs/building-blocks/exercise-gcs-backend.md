# Exercise: Setting Up a Remote GCS Backend

> Create a state bucket, move your first project's state into it, watch the lock, change the prefix with a migration, and clean up the copy left behind.

---

[Backends in Terraform](backends.md) explained what a remote backend is. This exercise sets one up: the bucket from [Exercise: Our First Terraform Project](exercise-first-project.md), with its state kept in Cloud Storage instead of on your disk.

## Before you start

You need the settings from [Setting Up Google Cloud](../getting-started/gcp-setup.md#6-save-your-settings): `TF_VAR_project_id` set, and Application Default Credentials. Everything this exercise creates costs nothing or close to it: a state file is a few kilobytes.

The code is in [`examples/building-blocks/gcs-backend/`](../../examples/building-blocks/gcs-backend/): the first project's files, plus a `backend` block.

## 1. Create the state bucket

A `gcs` backend stores state in a bucket, but Terraform doesn't create that bucket for you: it has to exist before `terraform init`. That's a chicken-and-egg problem. You want your infrastructure managed as code, yet the place where Terraform keeps its records has to be there before Terraform can run.

Here you'll create it by hand, with `gcloud`. Teams usually create it with a small, separate "bootstrap" Terraform configuration instead, as [Remote Backend on GCS](../state/remote-backend.md#the-chicken-and-egg-problem) in Part 6 shows.

```bash
gcloud storage buckets create "gs://$TF_VAR_project_id-tfstate" \
  --location=us-central1 \
  --uniform-bucket-level-access \
  --public-access-prevention

gcloud storage buckets update "gs://$TF_VAR_project_id-tfstate" --versioning
```

- **The name** is your project ID followed by `-tfstate`. Bucket names are global across all of Google Cloud, and your project ID makes it unique.
- **Uniform bucket-level access** and **public access prevention** mean access is through IAM only, and the bucket can never be made public. The state holds secrets.
- **Versioning** keeps the previous version of an object every time it's overwritten or deleted, so a bad write can be undone. State files are tiny, so the extra versions cost next to nothing. Turn it on for every state bucket.

```text
Creating gs://tf-tutorial-3fa9c1-tfstate/...
Updating gs://tf-tutorial-3fa9c1-tfstate/...
```

> **Two different locations.** The state bucket's location, `us-central1` here, is only where the state file is stored. It has nothing to do with where your infrastructure goes, which the provider's `region` and each resource's `location` decide. State kept in `us-central1` can describe resources anywhere.

## 2. Point Terraform at the bucket

The example's `versions.tf` adds a `backend "gcs"` block to the `terraform` block:

```hcl
terraform {
  ...
  backend "gcs" {
    bucket = "tf-tutorial-3fa9c1-tfstate"
    prefix = "gcs-backend"
  }
}
```

- **`bucket`** is the state bucket. **Replace `tf-tutorial-3fa9c1-tfstate` with your own bucket name**: a backend can't use variables, so there's no way to fill in your project ID for you. Having to edit the code like this is the problem [Exercise: Partial Backend Configuration](exercise-partial-backend.md) solves next.
- **`prefix`** is the folder inside the bucket. Every configuration that shares the bucket needs a prefix of its own.

`gcs` is one of several backends: there are also `s3`, `azurerm`, `consul`, `http` for a service you build yourself, and more, each with its own arguments. The [backend documentation](https://developer.hashicorp.com/terraform/language/backend) lists them.

## 3. Initialize and apply

```bash
cd examples/building-blocks/gcs-backend
terraform init
```

```text
Initializing the backend...

Successfully configured the backend "gcs"! Terraform will automatically
use this backend unless the backend configuration changes.
```

`init` already reads the bucket, so a mistake shows up here rather than later. With a typo in the bucket name:

```text
Error: Failed to get existing workspaces: querying Cloud Storage failed: storage: bucket doesn't exist: googleapi: Error 404: The specified bucket does not exist., notFound
```

Now create the bucket from the first project:

```bash
terraform apply
```

```text
google_storage_bucket.example_bucket: Creation complete after 4s [id=example-bucket-4c8697802f56]
Releasing state lock. This may take a few moments...

Apply complete! Resources: 2 added, 0 changed, 0 destroyed.

Outputs:

bucket_name = "example-bucket-4c8697802f56"
```

There's no `terraform.tfstate` in the directory anymore. Look in the state bucket instead:

```bash
gcloud storage ls -r "gs://$TF_VAR_project_id-tfstate"
```

```text
gs://tf-tutorial-3fa9c1-tfstate/:

gs://tf-tutorial-3fa9c1-tfstate/gcs-backend/:
gs://tf-tutorial-3fa9c1-tfstate/gcs-backend/default.tfstate
```

The state is the object `<prefix>/default.tfstate`. The `default` is the name of the workspace, which you won't need until much later. It's the same JSON you saw in [Terraform State](terraform-state.md):

```bash
gcloud storage cat "gs://$TF_VAR_project_id-tfstate/gcs-backend/default.tfstate"
```

```json
{
  "version": 4,
  "terraform_version": "1.17.3",
  "serial": 2,
  "lineage": "f4d41123-4ff8-914f-b9ef-4ccfa82649e9",
  "outputs": {
    "bucket_name": {
      "value": "example-bucket-4c8697802f56",
      "type": "string"
    }
  },
  "resources": [
  ...
```

## 4. Watch the lock

The `gcs` backend locks the state on its own; there's nothing to set up. Every command that could write state first creates a lock object next to it, `<prefix>/default.tflock`, and deletes it when done. That's the `Releasing state lock` line in the output above.

To see one, start a `terraform destroy`, and leave it waiting at the `Enter a value:` prompt. **Don't answer yet**, and when you do, answer `no`: the next step still needs the bucket. The lock is held the whole time the prompt waits. In a second terminal, in the same directory:

```bash
gcloud storage ls "gs://$TF_VAR_project_id-tfstate/gcs-backend/"
```

```text
gs://tf-tutorial-3fa9c1-tfstate/gcs-backend/default.tflock
gs://tf-tutorial-3fa9c1-tfstate/gcs-backend/default.tfstate
```

While the lock exists, anyone else who runs a command against this state is turned away. Try `terraform plan` in the second terminal:

```text
Error: Error acquiring the state lock

Error message: writing
"gs://tf-tutorial-3fa9c1-tfstate/gcs-backend/default.tflock" failed:
googleapi: Error 412: At least one of the pre-conditions you specified did
not hold., conditionNotMet
Lock Info:
  ID:        1797578325782864
  Path:      gs://tf-tutorial-3fa9c1-tfstate/gcs-backend/default.tflock
  Operation: OperationTypeApply
  Who:       you@laptop
  Version:   1.17.3
  Created:   2026-12-18 07:18:47.009148965 +0000 UTC
```

The 412 is how the lock works: Terraform writes the lock object only if it doesn't exist yet, and Cloud Storage guarantees that only one writer can win. `Who` tells you who holds it. The operation says `Apply` because a destroy is an apply that removes everything. Answer `no` in the first terminal, and the lock is released.

Other backends do this differently. The `s3` backend, for example, used to need a separate DynamoDB table for locking; it now uses `use_lockfile = true`, and the DynamoDB option is deprecated. With `gcs` it's built in.

## 5. Change the prefix

Suppose you want this configuration's state in a tidier place: `building-blocks/gcs-backend` instead of `gcs-backend`. Change the prefix in `versions.tf`:

```hcl
    prefix = "building-blocks/gcs-backend"
```

Terraform won't continue until you run `init` again, and plain `init` stops with the same `Backend configuration changed` error you saw in [Backends in Terraform](backends.md#try-it-change-a-backend), asking you to choose between `-migrate-state` and `-reconfigure`. Migrate:

```bash
terraform init -migrate-state
```

```text
Do you want to copy existing state to the new backend?
  Pre-existing state was found while migrating the previous "gcs" backend to the
  newly configured "gcs" backend. No existing state was found in the newly
  configured "gcs" backend. Do you want to copy this state to the new "gcs"
  backend? Enter "yes" to copy and "no" to start with an empty state.

  Enter a value: yes

Successfully configured the backend "gcs"! Terraform will automatically
use this backend unless the backend configuration changes.
```

`terraform plan` finds no changes: the state came along. Now list the bucket again:

```text
gs://tf-tutorial-3fa9c1-tfstate/building-blocks/gcs-backend/:
gs://tf-tutorial-3fa9c1-tfstate/building-blocks/gcs-backend/default.tfstate

gs://tf-tutorial-3fa9c1-tfstate/gcs-backend/:
gs://tf-tutorial-3fa9c1-tfstate/gcs-backend/default.tfstate
```

There are two. Terraform **copied** the state; it never deletes the old one.

## 6. Clean up the stale copy

Destroy the example bucket:

```bash
terraform destroy
```

```text
Destroy complete! Resources: 2 destroyed.
```

The new state is now empty:

```bash
gcloud storage cat "gs://$TF_VAR_project_id-tfstate/building-blocks/gcs-backend/default.tfstate"
```

```json
{
  "version": 4,
  "terraform_version": "1.17.3",
  "serial": 4,
  "lineage": "f4d41123-4ff8-914f-b9ef-4ccfa82649e9",
  "outputs": {},
  "resources": [],
  "check_results": null
}
```

But the old one, at `gcs-backend/default.tfstate`, still describes the bucket, with all its attributes. It's **stale**: no configuration uses it anymore, and it will never be updated. Worse, if the state held secrets, they're still in it. Normally you'd delete the old copy right after migrating, once `plan` confirms the new state works; here it waited until after the destroy, to show the two side by side. Delete it:

```bash
gcloud storage rm "gs://$TF_VAR_project_id-tfstate/gcs-backend/default.tfstate"
```

With versioning on, that isn't quite the end. Deleting an object in a versioned bucket keeps it as a noncurrent version, alongside any older ones, so it can be restored:

```bash
gcloud storage ls --all-versions "gs://$TF_VAR_project_id-tfstate/gcs-backend/default.tfstate"
```

```text
gs://tf-tutorial-3fa9c1-tfstate/gcs-backend/default.tfstate#1797578261999946
gs://tf-tutorial-3fa9c1-tfstate/gcs-backend/default.tfstate#1797578309626898
```

That's what makes versioning a safety net, and here, where the point is to get rid of the data, it's in the way. Delete every version under the old prefix:

```bash
gcloud storage rm --all-versions "gs://$TF_VAR_project_id-tfstate/gcs-backend/**"
```

Now only `building-blocks/gcs-backend/` is left.

But look at its versions too:

```bash
gcloud storage ls --all-versions "gs://$TF_VAR_project_id-tfstate/building-blocks/gcs-backend/default.tfstate"
```

```text
gs://tf-tutorial-3fa9c1-tfstate/building-blocks/gcs-backend/default.tfstate#1797578367296106
gs://tf-tutorial-3fa9c1-tfstate/building-blocks/gcs-backend/default.tfstate#1797578372915880
gs://tf-tutorial-3fa9c1-tfstate/building-blocks/gcs-backend/default.tfstate#1797578403923743
```

The current state is empty, but the two older versions are from before the destroy, and still describe the bucket in full. Versioning keeps every state you've ever had, secrets included. Deleting stale copies tidies up, but what actually protects the secrets is who can read the bucket: [Backends in Terraform](backends.md#the-rules-backends-follow) covers the permissions.

## Best practices

- **Keep state in a dedicated bucket**, with uniform bucket-level access, public access prevention, and versioning.
- **Add a lifecycle rule that deletes old versions**, such as all but the newest 10 noncurrent versions of each object. Every state write leaves one behind, and so does every lock, so a busy bucket piles them up. Part 6's [bootstrap bucket](../state/remote-backend.md#1-create-the-state-bucket) shows the rule.
- **Give every configuration its own `prefix`**, and never share one between two configurations.
- **Rely on the lock.** Never pass `-lock=false` to a command that writes state, and when a lock blocks you, find out who holds it before doing anything else.
- **After migrating, check with `plan`, then delete the old state**, all of its versions included, so nobody mistakes it for the real one.

## Clean up

The example's resources were destroyed in step 6. Put the example back the way it was, and remove its working directory:

```bash
git checkout versions.tf
rm -rf .terraform
```

**Keep the state bucket**: [Exercise: Partial Backend Configuration](exercise-partial-backend.md) uses it next. If you're stopping here, delete it with everything in it:

```bash
gcloud storage rm -r "gs://$TF_VAR_project_id-tfstate"
```

---

[← Backends in Terraform](backends.md) · [↑ Contents](../../README.md) · [Exercise: Partial Backend Configuration →](exercise-partial-backend.md)
