# Static Website Project: Creating the Bucket

> Create the Cloud Storage bucket that will hold the website.

---

The website is only files, so the first thing it needs is a place for them. This chapter sets up the project and creates an empty bucket.

## Before you start

Make a new directory to work in, with another one inside it for the pages:

```bash
mkdir -p static-website/website
cd static-website
```

Save the [two pages from the Overview](website-overview.md#the-two-pages) in `website/`. You should now have this:

```text
static-website/
└── website/
    ├── index.html
    └── error.html
```

The project's code is in [`examples/resources/static-website/`](../../examples/resources/static-website/), if you want to compare. It's the project as it stands at the end, so it also has what the later chapters add.

## Step 1: Set up the project

The setup is the same as in [your first project](../building-blocks/exercise-first-project.md#step-2-configure-the-google-provider), with two providers: `google` for the bucket, and `random` for its name.

`versions.tf`:

```hcl
terraform {
  required_version = ">= 1.10"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 8.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.0"
    }
  }
}
```

`providers.tf`:

```hcl
provider "google" {
  project = var.project_id
}
```

`variables.tf`:

```hcl
variable "project_id" {
  type        = string
  description = "The GCP project to build in. Set via TF_VAR_project_id."
}
```

There's no `region` this time. A bucket has a `location` of its own, and nothing else in this project needs one.

## Step 2: Write the bucket

Create `storage.tf`:

```hcl
# Bucket names are global across all of Google Cloud, so add a random suffix.
resource "random_id" "bucket_suffix" {
  byte_length = 4
}

resource "google_storage_bucket" "website" {
  name                        = "static-website-${random_id.bucket_suffix.hex}"
  location                    = "US-CENTRAL1"
  uniform_bucket_level_access = true

  # Delete the files along with the bucket. We have copies in website/.
  force_destroy = true
}
```

- **`name`** ends in a random suffix, because no two buckets in the world can share a name. Four bytes give eight characters, such as `d3dfdd2d`. The name will be part of the website's address, so everyone can see it.
- **`uniform_bucket_level_access`** means access is decided for the whole bucket, not file by file. In the next chapter, one rule opens all of it.
- **`force_destroy`** is about the end of the project. Google Cloud refuses to delete a bucket with files in it, and by default Terraform stops there too:

  ```text
  Error: Error trying to delete bucket static-website-d3dfdd2d without `force_destroy` set to true
  ```

  With `force_destroy = true`, Terraform deletes the files first. That's fine here, because you have copies of them. Never set it on a bucket whose files you can't replace.

## Step 3: Create it

```bash
terraform init
terraform fmt
terraform apply
```

The plan should show two resources:

```text
  # google_storage_bucket.website will be created
  # random_id.bucket_suffix will be created

Plan: 2 to add, 0 to change, 0 to destroy.
```

Type `yes`:

```text
random_id.bucket_suffix: Creating...
random_id.bucket_suffix: Creation complete after 0s [id=09_dLQ]
google_storage_bucket.website: Creating...
google_storage_bucket.website: Creation complete after 4s [id=static-website-d3dfdd2d]

Apply complete! Resources: 2 added, 0 changed, 0 destroyed.
```

The suffix comes first, because the bucket's name refers to it.

## Step 4: Check it

```bash
gcloud storage buckets list --filter="name~^static-website" \
  --format="table(name,location)"
```

```text
NAME                     LOCATION
static-website-d3dfdd2d  US-CENTRAL1
```

Your suffix is different. You can also see the bucket in the Console, under **Cloud Storage → Buckets**.

It's empty, and it's private: until you say otherwise, nobody on the internet can read what's in it. The next chapter changes both.

## Best practices

- **Use a random suffix for bucket names.** A good name is probably already taken.
- **Use `force_destroy` only when you have the files somewhere else.** Set it before you need it: it only works after an `apply`.

## Clean up

If you're going straight on, keep the bucket. An empty one costs nothing, so you can also leave it for a break. To remove it:

```bash
terraform destroy
```

`terraform apply` brings it back, with a new suffix.

---

[← Static Website Project: Overview](website-overview.md) · [↑ Contents](../../README.md) · [Static Website Project: Allowing Public Access →](website-public-access.md)
