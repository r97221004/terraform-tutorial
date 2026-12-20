# Static Website Project: Uploading Files with Terraform

> Upload the HTML files as objects, update a page without visitors seeing the old one, and destroy it all.

---

The website works, but you uploaded its pages by hand. Every time you change one, or build the website again, you'd have to remember to do it again. In this chapter Terraform takes over the files too.

## Before you start

Continue in your `static-website` directory, with the bucket running and `BUCKET` set:

```bash
BUCKET=$(gcloud storage buckets list --filter="name~^static-website" --format="value(name)")
```

If you destroyed everything, run `terraform apply` first. You don't need to upload the pages again.

## Step 1: Delete the files you uploaded

Terraform would replace them without asking, but this way you can see that it really uploads them:

```bash
gcloud storage rm "gs://$BUCKET/*.html"
```

If it says that nothing matched, the bucket was already empty.

## Step 2: Write the files as resources

A file in a bucket is called an **object**, and it's a resource like any other. At the end of `storage.tf`:

```hcl
# no-cache: check for a new version on every visit, so updates show right away.
resource "google_storage_bucket_object" "index" {
  bucket        = google_storage_bucket.website.name
  name          = "index.html"
  source        = "${path.module}/website/index.html"
  content_type  = "text/html"
  cache_control = "no-cache"
}

resource "google_storage_bucket_object" "error" {
  bucket        = google_storage_bucket.website.name
  name          = "error.html"
  source        = "${path.module}/website/error.html"
  content_type  = "text/html"
  cache_control = "no-cache"
}
```

If you copy the first block to write the second, change its label too, here from `index` to `error`. Two resources of the same type can't share one.

- **`name`** is what the file is called in the bucket, and **`source`** is where it is on your computer.
- **`content_type`** tells the browser that this is a web page, to be shown and not downloaded.
- **`cache_control`** solves the problem from [Allowing Public Access](website-public-access.md#changes-take-time-to-show), where visitors could see an old page for up to an hour. With `no-cache`, a copy is only used after checking that it's still the latest.

```bash
terraform fmt
terraform apply
```

```text
google_storage_bucket_object.index: Creation complete after 1s [id=static-website-d3dfdd2d-index.html]
google_storage_bucket_object.error: Creation complete after 2s [id=static-website-d3dfdd2d-error.html]

Apply complete! Resources: 2 added, 0 changed, 0 destroyed.
```

Both files are back, uploaded by Terraform this time:

```bash
gcloud storage ls "gs://$BUCKET"
```

```text
gs://static-website-d3dfdd2d/error.html
gs://static-website-d3dfdd2d/index.html
```

Two blocks for two files is fine. For a whole directory, one block with [`for_each`](intro-meta-arguments.md#count-and-for_each-several-from-one-block) can upload them all.

## Step 3: Update a page

In `website/index.html`, change `Hello from Cloud Storage` to `Hello from Terraform`. You haven't touched a `.tf` file, but look at the plan:

```bash
terraform apply
```

```text
  # google_storage_bucket_object.index will be updated in-place
  ~ resource "google_storage_bucket_object" "index" {
      ~ detect_md5hash      = "EITCzPHbjBu0oGprOLEqVg==" -> "different hash"
        name                = "index.html"
    }

Plan: 0 to add, 1 to change, 0 to destroy.
```

Terraform compares a **hash** of your file, a short fingerprint of its content, with the one in the bucket. They differ, so it uploads the file again. `error.html` is the same as before, so it's left alone.

Type `yes`, then look at the page:

```bash
curl "$(terraform output -raw url)"
```

```text
    <h1>Hello from Terraform</h1>
```

**If you still see the old page**, it's a copy from when you uploaded by hand, without `no-cache`. It goes away within an hour. To see the new page now, add `?v=2` to the end of the address, which makes it a different address, with no old copy.

Once the old copy is gone, every later change shows right away.

## Step 4: Destroy everything

```bash
terraform destroy
```

```text
google_storage_bucket_iam_member.public_read: Destroying...
google_storage_bucket_object.index: Destroying...
google_storage_bucket_object.error: Destroying...
google_storage_bucket_object.index: Destruction complete after 1s
google_storage_bucket_object.error: Destruction complete after 1s
google_storage_bucket_iam_member.public_read: Destruction complete after 6s
google_storage_bucket.website: Destroying...
google_storage_bucket.website: Destruction complete after 3s
random_id.bucket_suffix: Destroying...
random_id.bucket_suffix: Destruction complete after 0s

Destroy complete! Resources: 5 destroyed.
```

The files go before the bucket, because they refer to it. Terraform only does this for files it manages. For any you upload by hand, you still need [`force_destroy`](website-bucket.md#step-2-write-the-bucket).

Your code is still here: one `terraform apply` builds the whole website again, pages included, at a new address.

## What you learned

- **A static website needs no server**, only files in a public bucket.
- **Public access is something you allow on purpose**: for one bucket, and only for reading.
- **Terraform can manage files too.** That's good for a few small ones, like these. For many or large files, let Terraform create the bucket, and upload with `gcloud storage`.
- **Set `cache_control` from the start.** It doesn't help with copies that were made before it.
- **Outputs pass on what others need**, such as the website's address, to people and to scripts.

That's the end of Part 4, with two complete projects built. 🎉 Part 5 is about data sources, which read things that already exist instead of creating them.

---

[← Static Website Project: Configuring the Website](website-configuration.md) · [↑ Contents](../../README.md) · [Introduction to Data Sources →](../data-sources/intro-data-sources.md)
