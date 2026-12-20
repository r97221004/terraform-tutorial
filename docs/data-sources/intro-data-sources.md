# Introduction to Data Sources

> What data sources are, and when to read something instead of creating it.

---

So far, your code created everything it used: the network, then the VM in it; the bucket, then the files in it. At work, you often can't. The network is already there, another team looks after it, and you only need to put your VM in it.

You can't create it, because it already exists. And you don't want to take it over, because then changing it, and not breaking it, would be your job.

A **data source** is the way out. It **reads** something that already exists, so your code can use it without managing it:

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
    subgraph theirs["👥 another team manages"]
        vpc["🌐 VPC"]
        sa["🪪 service account"]
    end

    subgraph ours["🛠️ your configuration"]
        dvpc["🔍 data source"]
        dsa["🔍 data source"]
        vm["🖥️ your VM"]
        db["🗄️ your database"]
    end

    vpc -.->|"read"| dvpc
    sa -.->|"read"| dsa
    dvpc ==> vm
    dvpc ==> db
    dsa ==> vm

    classDef eng fill:#7B42BC,stroke:#4C1D95,stroke-width:3px,color:#FFFFFF
    classDef tgt fill:#0F172A,stroke:#16A34A,stroke-width:2px,color:#FFFFFF
    classDef ctrl fill:#0F172A,stroke:#2563EB,stroke-width:2px,color:#FFFFFF
    class vpc,sa ctrl
    class dvpc,dsa eng
    class vm,db tgt
    style theirs fill:#1E293B,stroke:#2563EB,color:#FFFFFF,fillStyle:solid
    style ours fill:#1E293B,stroke:#16A34A,color:#FFFFFF,fillStyle:solid
```

## Before you start

The example plays this through with a bucket, which is quicker to create than a network, and costs practically nothing:

```bash
cd examples/data-sources/intro-data-sources
terraform init
```

First, be the other team. Create a bucket by hand, and let Terraform know its name:

```bash
export TF_VAR_shared_bucket="shared-files-$RANDOM$RANDOM"
gcloud storage buckets create "gs://$TF_VAR_shared_bucket" --location=us-central1 \
  --uniform-bucket-level-access
```

## Read it, then use it

Now be yourself. You want to put a file in their bucket. From [`main.tf`](../../examples/data-sources/intro-data-sources/main.tf):

```hcl
# Another team manages this bucket. Terraform only reads it.
data "google_storage_bucket" "shared" {
  name = var.shared_bucket
}

# This file is ours. It goes into their bucket.
resource "google_storage_bucket_object" "note" {
  bucket  = data.google_storage_bucket.shared.name
  name    = "note.txt"
  content = "This bucket is in ${data.google_storage_bucket.shared.location}.\n"
}

output "bucket_location" {
  value = data.google_storage_bucket.shared.location
}
```

A data source looks much like a resource, with two differences:

- **The block starts with `data`.** What you write inside says **which** object to find, not how to build one. Here, the name is enough.
- **You refer to it with `data.` in front**: `data.google_storage_bucket.shared.location`. You never wrote the location anywhere. Terraform asks Google Cloud for it.

```bash
terraform apply
```

```text
data.google_storage_bucket.shared: Reading...
data.google_storage_bucket.shared: Read complete after 5s [id=shared-files-215772075]

  # google_storage_bucket_object.note will be created

Plan: 1 to add, 0 to change, 0 to destroy.

Changes to Outputs:
  + bucket_location = "US-CENTRAL1"
```

Terraform reads the bucket first, before it plans anything. And the plan adds **one** thing, your file. The bucket isn't counted, because nothing happens to it. Type `yes`, then read the file:

```bash
gcloud storage cat "gs://$TF_VAR_shared_bucket/note.txt"
```

```text
This bucket is in US-CENTRAL1.
```

## It stays theirs

Destroy your configuration:

```bash
terraform destroy
```

```text
google_storage_bucket_object.note: Destroying...
google_storage_bucket_object.note: Destruction complete after 1s

Destroy complete! Resources: 1 destroyed.
```

```bash
gcloud storage ls --buckets "gs://shared-files-*"
```

```text
gs://shared-files-215772075/
```

Your file is gone, and their bucket is still there. With a `resource` block for the bucket, Terraform would manage it, and `destroy` would remove it too.

## If it doesn't exist

Now be the other team again, and delete the bucket:

```bash
gcloud storage rm --recursive "gs://$TF_VAR_shared_bucket"
```

Then plan:

```bash
terraform plan
```

```text
Planning failed. Terraform encountered an error while generating this plan.

Error: googleapi: Error 404: The specified bucket does not exist., notFound

  with data.google_storage_bucket.shared,
  on main.tf line 6, in data "google_storage_bucket" "shared":
```

A data source never creates what it can't find. That's useful: you hear about a wrong name before anything is changed.

The bucket existing isn't always enough. You also need permission to read it, so at work you may have to ask the other team for it.

## What else you can read

Using another team's infrastructure is the most common reason, but not the only one. The next chapters read:

| Chapter | Reads |
|---|---|
| [Fetching Image Data](exercise-image.md) | the newest image for a VM |
| [Fetching Project and Region Information](exercise-project-region.md) | where Terraform is working |
| [Fetching VPC Data](exercise-vpc.md) | a network you didn't create |
| [Fetching Zones](demo-zones.md) | the zones a region has |
| [Creating IAM Policies](exercise-iam-policies.md) | nothing from outside: it builds a policy for you |

[Resources & Data Sources](../core-language/resources-and-data-sources.md#data-sources) in Part 6 covers the details, such as when exactly Terraform reads them.

## Best practices

- **If someone else manages it, read it.** Every real object should be managed in one place only.
- **If your own configuration creates it, refer to the resource.** You don't need a data source for that.

## Clean up

The bucket and the file are already gone. Remove the variable and the working files:

```bash
unset TF_VAR_shared_bucket
rm -rf .terraform terraform.tfstate terraform.tfstate.backup
```

---

[← Static Website Project: Uploading Files with Terraform](../resources/website-upload.md) · [↑ Contents](../../README.md) · [Exercise: Fetching Image Data →](exercise-image.md)
