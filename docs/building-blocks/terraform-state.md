# Terraform State

> What the state file records, why Terraform can't work without it, why it must be guarded, and how locking keeps two runs from colliding.

---

Every `apply` so far left a `terraform.tfstate` file behind, and some chapters mentioned it in passing. This chapter is about the file itself: what's in it, what Terraform uses it for, and why it needs protecting.

In one sentence: **state maps the resources in your configuration to the real objects they created.** Your code says `google_storage_bucket.example_bucket`; Google Cloud knows a bucket called `example-bucket-3815625144a5`. The state file is the only place that connects the two.

## Try it: a project that runs on your machine

This chapter's example, [`examples/building-blocks/terraform-state/`](../../examples/building-blocks/terraform-state/), needs no cloud account. Its "real-world objects" are a file on your disk and a few random values:

```hcl
resource "random_id" "suffix" {
  byte_length = 4
}

# A secret. Terraform hides it in plan output, but not in the state file.
resource "random_password" "db" {
  length  = 16
  special = false
}

# A real file on disk: the "real-world object" for this chapter.
resource "local_file" "app_config" {
  filename = "${path.module}/out/app.conf"
  content  = "name=app-${random_id.suffix.hex}\n"
}

# Takes 30 seconds to create: time to try a second command meanwhile.
resource "time_sleep" "wait" {
  create_duration = "30s"
}
```

Its outputs are `app_name`, built from the suffix, and `db_password`, marked `sensitive`. Apply it:

```bash
cd examples/building-blocks/terraform-state
terraform init
terraform apply
```

```text
Apply complete! Resources: 4 added, 0 changed, 0 destroyed.

Outputs:

app_name = "app-d3a8fd25"
db_password = <sensitive>
```

The apply takes 30 seconds because of `time_sleep`; [locking](#state-locking), below, uses that pause. Before the apply, the directory had only `.tf` files. Now it also has `out/app.conf` and `terraform.tfstate`.

## What's in the file

`terraform.tfstate` is JSON. Shortened, here's what this apply wrote:

```json
{
  "version": 4,
  "terraform_version": "1.17.3",
  "serial": 5,
  "lineage": "b899612e-4733-78bd-8333-cb094d5058ee",
  "outputs": {
    "app_name": { "value": "app-d3a8fd25", "type": "string" },
    "db_password": { "value": "e0xcthgvSH5IfWy0", "type": "string", "sensitive": true }
  },
  "resources": [
    {
      "mode": "managed",
      "type": "local_file",
      "name": "app_config",
      "provider": "provider[\"registry.terraform.io/hashicorp/local\"]",
      "instances": [
        {
          "attributes": {
            "content": "name=app-d3a8fd25\n",
            "filename": "./out/app.conf",
            "id": "2d35d2eb43332c1d8ac6972b83c5953e4aa7c8a0",
            ...
          },
          "dependencies": ["random_id.suffix"]
        }
      ]
    },
    {
      "mode": "managed",
      "type": "random_password",
      "name": "db",
      "instances": [
        {
          "attributes": {
            "length": 16,
            "result": "e0xcthgvSH5IfWy0",
            ...
          },
          "sensitive_attributes": [ ... "result" ... ]
        }
      ]
    },
    ...
  ]
}
```

| Part | What it is |
|---|---|
| `resources` | one entry per resource: its `type` and `name` from your code, the provider that manages it, and under `attributes`, everything the provider knows about the real object, including its `id` |
| `dependencies` | which other resources this one depends on, recorded from the references in your code |
| `outputs` | the value of every output, as of the last apply |
| `serial` | goes up by one every time the state is written |
| `lineage` | an ID given to the state when it's first created, so Terraform can tell two different states apart |
| `version`, `terraform_version` | the file format, and the Terraform version that last wrote it |

The `type` and `name` together, `local_file.app_config`, are the address in your code; the `id` is what the provider uses to find the real object. That pair is the mapping this chapter opened with.

Put together, the file's main job is the mapping, with the details Terraform needs to use it; the rest comes along with it:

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
    subgraph main["🎯 Main job: the mapping"]
        res["📄 resources<br/>from your code"]
        bind["🔗 binding to<br/>real objects"]
        meta["🗂️ metadata"]
    end
    subgraph also["📦 Also in the file"]
        outs["📤 outputs"]
        sec["🔓 sensitive values<br/>inside resources and outputs,<br/>in plain text"]
    end
    back["⚙️ backend configuration<br/>not in the state: kept in<br/>.terraform/terraform.tfstate"]

    res --- bind
    bind --- meta

    classDef ctrl fill:#0F172A,stroke:#2563EB,stroke-width:2px,color:#FFFFFF
    classDef eng fill:#7B42BC,stroke:#4C1D95,stroke-width:3px,color:#FFFFFF
    classDef tgt fill:#0F172A,stroke:#16A34A,stroke-width:2px,color:#FFFFFF
    classDef bad fill:#0F172A,stroke:#DC2626,stroke-width:2px,color:#FFFFFF
    class res,bind,meta eng
    class outs tgt
    class sec bad
    class back ctrl
    style main fill:#000000,stroke:#94A3B8,color:#FFFFFF,fillStyle:solid
    style also fill:#000000,stroke:#94A3B8,color:#FFFFFF,fillStyle:solid
```

You'll sometimes read that the state also holds the backend configuration. Not quite: when you run `init` with a backend, Terraform records which backend you chose in a different file, `.terraform/terraform.tfstate`, inside the working directory. Despite its name, it isn't your state: it only says where the state is, and the state itself lives wherever the backend puts it.

[Demo: Inspecting the State of Our Project](demo-inspecting-state.md) reads a real GCP state file, and the commands that show it without opening the JSON.

> 📌 **Never edit `terraform.tfstate` by hand.** A typo can make Terraform lose track of real resources. When the state needs changing, Terraform has commands for it, which later chapters use.

## Secrets are stored in plain text

Look at `db_password` in the state above: `e0xcthgvSH5IfWy0`, in plain text. Marking a value `sensitive` only hides it in Terraform's **output**: the plan shows `(sensitive value)` and the apply prints `<sensitive>`. The state file still holds the real value, because Terraform needs it on the next run. So does `terraform output -raw db_password`, which prints it for anyone who can read the state.

The same goes for real secrets: a database password, a service account key, a connection string. **Anyone who can read your state can read every secret in it.** So:

- never commit state to Git; this repository's `.gitignore` excludes `*.tfstate` for that reason;
- keep shared state somewhere with access control, such as a Cloud Storage bucket that only the people and pipelines that run Terraform can read, as [Backends in Terraform](backends.md) sets up.

## Terraform can't work without it

Every `plan` starts from the state. Without it, Terraform wouldn't know that `local_file.app_config` already exists, and would plan to create it again. For a bucket with a fixed name, the create would fail, because the bucket it made before already has that name. With a random suffix, like [the last exercise's bucket](exercise-cli.md), it's worse: the suffix would be generated anew too, and Terraform would quietly create a second bucket next to the first, which it no longer knows about. State is how Terraform knows which objects are its own.

The state also keeps the **dependencies** between resources, as you saw in the JSON. Terraform works out the order from your code on every run, and runs independent resources in parallel, as the `time_sleep` did here alongside the others. But when you delete a resource **from your code**, the code no longer says what it depended on. The `dependencies` in state still do, so Terraform can delete things in a safe order.

## Refresh, and drift

Before every plan, Terraform **refreshes**: for each resource in state, it asks the provider to read the real object, and compares three things:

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
    code["📄 configuration<br/>what you want"]
    state["🗂️ state<br/>what Terraform last knew"]
    real["☁️ real objects<br/>what exists now"]
    plan["📋 plan<br/>changes that make real<br/>match the configuration"]

    state -->|"refresh: read each object<br/>through its provider"| real
    real -->|"updated values"| plan
    code --> plan

    classDef ctrl fill:#0F172A,stroke:#2563EB,stroke-width:2px,color:#FFFFFF
    classDef eng fill:#7B42BC,stroke:#4C1D95,stroke-width:3px,color:#FFFFFF
    classDef tgt fill:#0F172A,stroke:#16A34A,stroke-width:2px,color:#FFFFFF
    class code ctrl
    class state,plan eng
    class real tgt
```

When someone changes a real object outside Terraform, by hand in the Console or with a script, the real object no longer matches the code. That's **drift**. For Terraform, **the configuration is the source of truth**: the plan proposes whatever brings the real object back in line with it.

Try it: edit the file by hand, then plan.

```bash
echo "name=edited-by-hand" > out/app.conf
terraform plan
```

```text
local_file.app_config: Refreshing state... [id=2d35d2eb43332c1d8ac6972b83c5953e4aa7c8a0]
...
  # local_file.app_config will be created
  + resource "local_file" "app_config" {
      + content              = <<-EOT
            name=app-d3a8fd25
        EOT
      ...
      + filename             = "./out/app.conf"
    }

Plan: 1 to add, 0 to change, 0 to destroy.
```

The refresh read the file, and the local provider treats a file whose content no longer matches as gone, so the plan creates it again, with the content from the code. `terraform apply` puts back `name=app-d3a8fd25`, and your hand edit is lost.

Terraform only reverts what the configuration manages. If someone changes a setting your code doesn't mention, Terraform usually just records the new value, and drift there goes unnoticed. And if you want to keep a change made outside Terraform, the fix is to change the code to match it. [State & Drift](../state/state-basics.md) in Part 6 shows drift on a real bucket, and both ways of handling it.

## Where state lives

By default, in `terraform.tfstate` in the configuration's directory: the **local backend**. Before overwriting it, Terraform keeps the previous version as `terraform.tfstate.backup`. That's fine for learning alone, and a problem for a team: everyone needs the same, current state, and a file on one laptop can't be shared safely.

So teams use a **remote backend**: the state lives in shared storage, such as a Cloud Storage bucket (`gcs`), Amazon S3, Azure Blob Storage, or HCP Terraform. The [`backend` block](terraform-configuration.md#backend-where-state-goes) chooses one. [Backends in Terraform](backends.md) is next, and [Exercise: Setting Up a Remote GCS Backend](exercise-gcs-backend.md) moves state into a bucket.

## State locking

Two `apply`s writing the same state at the same time could leave it corrupted, or describing neither run correctly. So most commands that use the state, `plan` included, first **lock** it. If someone else holds the lock, the second command doesn't wait: it stops with an error.

Try it: start an apply, and while `time_sleep` is waiting, run a plan in a second terminal:

```bash
terraform destroy -auto-approve   # start from nothing, so the apply below takes 30 seconds
terraform apply -auto-approve
```

```bash
# in a second terminal, in the same directory, within those 30 seconds
terraform plan
```

```text
Error: Error acquiring the state lock

Error message: resource temporarily unavailable
Lock Info:
  ID:        5f2bbd84-991f-eaee-a6a6-691d49792bee
  Path:      terraform.tfstate
  Operation: OperationTypeApply
  Who:       you@laptop
  Version:   1.17.3
  Created:   2026-12-18 06:10:26.000519991 +0000 UTC
  Info:      


Terraform acquires a state lock to protect the state from being written
by multiple users at the same time. Please resolve the issue above and try
again. For most commands, you can disable locking with the "-lock=false"
flag, but this is not recommended.
```

The lock says who holds it, since when, and for which operation. With local state, the lock is a lock on the file, held by your operating system, and a `.terraform.tfstate.lock.info` file holds those details while it's held. The same protection matters far more for a team: the `gcs` backend locks the state in its bucket, so while developer A's `apply` runs, developer B's fails instead of writing over it. Once the first apply completes, the lock is released and B can run again.

To wait for the lock instead of failing, give a timeout:

```bash
terraform plan -lock-timeout=60s
```

```text
Acquiring state lock. This may take a few moments...
...
No changes. Your infrastructure matches the configuration.
```

Run during the 30-second apply, this plan waited until the apply released the lock, then ran. In CI, where two pipelines can overlap, a timeout like this is common.

`-lock=false` skips the check. Don't use it: the lock is the only thing standing between two runs and a corrupted state.

## Best practices

- **Never edit the state file by hand**, and never delete it while it still describes real resources.
- **Treat state as a secret.** Never commit it; keep shared state in a backend with access control.
- **Use a remote backend with locking for anything shared**, and don't turn locking off.
- **Change things through Terraform**, so the code stays the source of truth. When something must be changed by hand, update the code to match.

## Clean up

Nothing in the cloud. Remove the file and the random values:

```bash
terraform destroy
```

`destroy` deletes `out/app.conf` but leaves the empty `out/` directory; delete it too if you like. Git ignores it either way.

---

[← Exercise: Exploring the Most Common CLI Commands](exercise-cli.md) · [↑ Contents](../../README.md) · [Demo: Inspecting the State of Our Project →](demo-inspecting-state.md)
