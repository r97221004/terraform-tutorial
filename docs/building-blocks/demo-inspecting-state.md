# Demo: Inspecting the State of Our Project

> Watch the files Terraform writes as the first project goes through plan, apply, and destroy, read its state file line by line, and meet the commands that read state for you.

---

[Terraform State](terraform-state.md) explained what state is, with a project that never left your machine. This demo goes back to the bucket from [Exercise: Our First Terraform Project](exercise-first-project.md) and watches what Terraform writes to disk at each step: the state file itself, the lock file while a command runs, and the backup it leaves behind.

The configuration has no `backend` block, so Terraform uses the **local backend**: state lives in the project's directory, where you can open it. A remote backend stores the same file, with the same structure, somewhere else.

## Before you start

- The `first-project` directory, as in [Exercise: Exploring the Most Common CLI Commands](exercise-cli.md#before-you-start), with your credentials and `TF_VAR_project_id` set.
- Its resources destroyed, so you start from nothing: `terraform state list` prints nothing.
- Your editor's file explorer open on the directory, with hidden files shown, so you can see files appear and disappear.

The bucket exists for a few minutes and holds nothing, so it costs practically nothing.

## Step 1: `init`, and the `.terraform` directory

```bash
terraform init
```

`init` creates `.terraform`, Terraform's working directory, and downloads the providers into it, for your platform. The last folder is named after your operating system and CPU, so yours may differ from `linux_amd64`:

```text
.terraform/
└── providers/
    └── registry.terraform.io/
        └── hashicorp/
            ├── google/8.7.0/linux_amd64/     130 MB
            └── random/3.9.1/linux_amd64/      18 MB
```

That's all: no state yet. With a `backend` block, `init` would also write `.terraform/terraform.tfstate`, the record of [which backend you chose](terraform-state.md#whats-in-the-file); without one, there's nothing to record. `.terraform` holds only things `init` can download again, so it's never committed, and deleting it is safe.

## Step 2: `plan`, and the files that come and go

```bash
terraform plan
```

Watch the directory while it runs. Two files appear, and disappear when the plan ends:

| File | Why it's there |
|---|---|
| `.terraform.tfstate.lock.info` | the [lock](terraform-state.md#state-locking): `plan` locks the state while it reads it |
| `terraform.tfstate` | an empty state, created while the command runs, since this project has no state yet |

A plan changes nothing, so it leaves nothing behind. Afterwards the directory looks just as it did before.

## Step 3: `apply`, and the state file

```bash
terraform apply
```

Answer `yes`. This time `terraform.tfstate` stays: it now records two real objects. Open it. It's 108 lines; here it is, with a few lines shortened:

```json
{
  "version": 4,
  "terraform_version": "1.17.3",
  "serial": 3,
  "lineage": "a35058a5-3805-e6be-eae0-583b586106b7",
  "outputs": {
    "bucket_name": {
      "value": "example-bucket-7a4eab8b56ca",
      "type": "string"
    }
  },
  "resources": [
    {
      "mode": "managed",
      "type": "google_storage_bucket",
      "name": "example_bucket",
      "provider": "provider[\"registry.terraform.io/hashicorp/google\"]",
      "instances": [
        {
          "schema_version": 4,
          "attributes": {
            "autoclass": [],
            "cors": [],
            "default_event_based_hold": false,
            "deletion_policy": "DELETE",
            "effective_labels": {
              "goog-terraform-provisioned": "true"
            },
            "force_destroy": false,
            "id": "example-bucket-7a4eab8b56ca",
            "lifecycle_rule": [],
            "location": "US-CENTRAL1",
            "name": "example-bucket-7a4eab8b56ca",
            "project": "tf-tutorial-3fa9c1",
            "project_number": 123456789012,
            "public_access_prevention": "inherited",
            "self_link": "https://www.googleapis.com/storage/v1/b/example-bucket-7a4eab8b56ca",
            "soft_delete_policy": [
              {
                "effective_time": "2026-12-18T06:22:00.949Z",
                "retention_duration_seconds": 604800
              }
            ],
            "storage_class": "STANDARD",
            "time_created": "2026-12-18T06:22:00.949Z",
            "uniform_bucket_level_access": true,
            "url": "gs://example-bucket-7a4eab8b56ca",
            "versioning": [],
            ...
          },
          "sensitive_attributes": [],
          "identity": {
            "name": "example-bucket-7a4eab8b56ca",
            "project": "tf-tutorial-3fa9c1"
          },
          "private": "eyJlMmJmYjczMC1lY2FhLTExZTYtOGY4OC0zNDM2M2JjN2M0YzAiOnsi...",
          "dependencies": [
            "random_id.bucket_suffix"
          ]
        }
      ]
    },
    {
      "mode": "managed",
      "type": "random_id",
      "name": "bucket_suffix",
      "provider": "provider[\"registry.terraform.io/hashicorp/random\"]",
      "instances": [
        {
          "schema_version": 0,
          "attributes": {
            "b64_std": "ek6ri1bK",
            "b64_url": "ek6ri1bK",
            "byte_length": 6,
            "dec": "134478304073418",
            "hex": "7a4eab8b56ca",
            "id": "ek6ri1bK",
            "keepers": null,
            "prefix": null
          },
          "sensitive_attributes": []
        }
      ]
    }
  ],
  "check_results": null
}
```

Read it from the top:

- **`outputs`**: `bucket_name`, with the value the apply printed at the end.
- **`resources`** is a list, with one entry per resource: the bucket first, then the suffix. Each names its `type`, its `name`, and the provider that manages it.
- **`attributes`** is everything the provider knows about the real object. You set three of the bucket's arguments; the state has over thirty attributes. The rest came from Google Cloud: defaults like `storage_class`, generated values like `self_link` and `time_created`, and empty lists for features you didn't use.
- **`identity`** is how the provider identifies the real bucket: its name and project.
- **`private`** is data the provider keeps for its own use, here the bucket's create, read, and update timeouts. Terraform passes it back to the provider without looking inside.
- **`dependencies`** says the bucket depends on `random_id.bucket_suffix`. While your code still says so, Terraform takes the order from the code; this record matters once the code doesn't, as [Terraform State](terraform-state.md#terraform-cant-work-without-it) explained.

The suffix's entry is short, because a `random_id` has only a few attributes. They're the same ones you can refer to in your code, and you can ask for any of them with `terraform console`:

```bash
terraform console
```

```text
> google_storage_bucket.example_bucket.url
"gs://example-bucket-7a4eab8b56ca"
> google_storage_bucket.example_bucket.soft_delete_policy[0].retention_duration_seconds
604800
> random_id.bucket_suffix.hex
"7a4eab8b56ca"
```

Type `exit` to leave. `console` reads its values from the state, so this is a quick way to look up one attribute, or to try an expression before you put it in your code.

## Don't read the JSON: ask Terraform

108 lines for one bucket and one suffix. A real project, with networks, clusters, and service accounts, has state files thousands or tens of thousands of lines long, full of values you don't need, and of secrets. The file is there for Terraform, not for you. To look something up, use the commands that read it for you:

| Command | Shows |
|---|---|
| `terraform state list` | the address of every resource in state, one per line |
| `terraform state show ADDRESS` | every attribute of one resource |
| `terraform output` | the outputs |
| `terraform console` | the value of any expression, such as one attribute |
| `terraform show` | everything in state, in a readable form; `-json` for scripts |

For example:

```bash
terraform state list
terraform state show random_id.bucket_suffix
```

```text
google_storage_bucket.example_bucket
random_id.bucket_suffix

# random_id.bucket_suffix:
resource "random_id" "bucket_suffix" {
    b64_std     = "ek6ri1bK"
    b64_url     = "ek6ri1bK"
    byte_length = 6
    dec         = "134478304073418"
    hex         = "7a4eab8b56ca"
    id          = "ek6ri1bK"
}
```

These commands work the same with a remote backend, where there's no file on your disk to open.

## Step 4: a lock you can see

```bash
terraform destroy
```

Terraform shows the plan and asks `Do you really want to destroy all resources?`. **Don't answer yet.** Look at the directory: `.terraform.tfstate.lock.info` is back, and it holds the details of the lock. The file is one line of JSON; here it is spread out:

```json
{
  "ID": "4742b90a-44b2-c5da-d18b-9f3f46874147",
  "Operation": "OperationTypeApply",
  "Info": "",
  "Who": "you@laptop",
  "Version": "1.17.3",
  "Created": "2026-12-18T06:22:23.419447475Z",
  "Path": "terraform.tfstate"
}
```

Terraform holds the lock the whole time it waits for your answer, so nothing else can change the state between the plan you're reading and the destroy you're about to approve. The operation says `OperationTypeApply` because `destroy` is `apply -destroy` under another name.

Answer `no`. Terraform prints `Destroy cancelled.`, releases the lock, and the file disappears.

## Step 5: destroy, and the backup

Run `terraform destroy` again, and this time answer `yes`:

```text
google_storage_bucket.example_bucket: Destroying... [id=example-bucket-7a4eab8b56ca]
google_storage_bucket.example_bucket: Destruction complete after 3s
random_id.bucket_suffix: Destroying... [id=ek6ri1bK]
random_id.bucket_suffix: Destruction complete after 0s

Destroy complete! Resources: 2 destroyed.
```

The bucket went first, then the suffix it depends on: the reverse of the order they were created in. Now there are two state files:

- **`terraform.tfstate`**: the current state, with no resources left. The `lineage` is the same as before, and the `serial` has gone up.
- **`terraform.tfstate.backup`**: the state as it was before this command ran, still with the bucket and the suffix, all 108 lines.

The backup is a single copy, overwritten by the next command that changes the state, so it's a safety net for one mistake at most. In practice it's rarely used. Teams keep state in a [remote backend](backends.md), and recover from a bad change by fixing the code and applying again, or, with a Cloud Storage backend, by restoring an earlier version of the state object from the bucket's object versioning, which [Remote Backend on GCS](../state/remote-backend.md#recovering-an-old-state) in Part 5 shows.

## Best practices

- **Look things up with `state list`, `state show`, `output`, and `console`**, not by opening the JSON.
- **Never edit the state file, or its backup, by hand.**
- **Don't leave a command waiting at its prompt**: it holds the lock, and blocks everyone else using the same state.
- **Don't count on `terraform.tfstate.backup`.** Use a remote backend with versioning.

## Clean up

The bucket is gone already. Check that nothing is left:

```bash
terraform state list
```

It prints nothing. The directory can stay; nothing in it costs anything.

---

[← Terraform State](terraform-state.md) · [↑ Contents](../../README.md) · [Backends in Terraform →](backends.md)
