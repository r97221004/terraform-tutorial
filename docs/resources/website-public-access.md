# Static Website Project: Allowing Public Access

> What keeps a bucket private by default, and how to let everyone read this one.

---

A new bucket is private, which is what you want almost every time. A website is the exception: everyone should be able to read it. In this chapter you put the two pages in the bucket, and open it for reading, and nothing more.

## Before you start

Continue in your `static-website` directory. If you removed the bucket, `terraform apply` brings it back. Then save its name, which the commands below use:

```bash
BUCKET=$(gcloud storage buckets list --filter="name~^static-website" --format="value(name)")
```

## Step 1: Upload the pages by hand

You need something to read, so upload both pages. The last chapter of the project does this with Terraform.

```bash
gcloud storage cp website/*.html "gs://$BUCKET"
gcloud storage ls "gs://$BUCKET"
```

```text
gs://static-website-d3dfdd2d/error.html
gs://static-website-d3dfdd2d/index.html
```

You can see them because you're signed in. `curl` isn't, so it sees what everyone else sees:

```bash
curl "https://storage.googleapis.com/$BUCKET/index.html"
```

```text
<Error><Code>AccessDenied</Code><Message>Access denied.</Message><Details>Anonymous caller does not have storage.objects.get access to the Google Cloud Storage object. …
```

## Two things decide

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
    anyone(["🌍 anyone"])
    pap{"public access<br/>prevention"}
    iam{"does a rule<br/>allow allUsers?"}
    file["📄 index.html"]
    denied["🚫 access denied"]

    anyone ==> pap
    pap ==>|"off"| iam
    pap -->|"enforced"| denied
    iam ==>|"yes"| file
    iam -->|"no"| denied

    classDef ctrl fill:#0F172A,stroke:#2563EB,stroke-width:2px,color:#FFFFFF
    classDef eng fill:#7B42BC,stroke:#4C1D95,stroke-width:3px,color:#FFFFFF
    classDef tgt fill:#0F172A,stroke:#16A34A,stroke-width:2px,color:#FFFFFF
    classDef bad fill:#0F172A,stroke:#DC2626,stroke-width:2px,color:#FFFFFF
    class anyone ctrl
    class pap,iam eng
    class file tgt
    class denied bad
```

- **Public access prevention** is a safety switch. While it's enforced, nobody can make the bucket public, not even by mistake.
- **An access rule** says who can do what. Even with the switch off, the bucket stays private until a rule lets everyone in.

On AWS, these are the *public access block* and the *bucket policy*.

## Step 2: Leave the switch off

In `storage.tf`, add the `public_access_prevention` line to the bucket:

```hcl
resource "google_storage_bucket" "website" {
  name                        = "static-website-${random_id.bucket_suffix.hex}"
  location                    = "US-CENTRAL1"
  uniform_bucket_level_access = true
  public_access_prevention    = "inherited"

  # Delete the files along with the bucket. We have copies in website/.
  force_destroy = true
}
```

- **`"inherited"`** means the bucket has no block of its own. It follows your organization or project, which usually has none either.
- **`"enforced"`** turns the block on. Use it for every bucket that shouldn't be public.

```bash
terraform plan
```

```text
No changes. Your infrastructure matches the configuration.
```

`inherited` is the default, so nothing changes. Writing it down still helps: whoever reads the code can see that this bucket is meant to be public.

## Step 3: Let everyone read

At the end of `storage.tf`:

```hcl
# Anyone on the internet can read the files, but not list, change, or delete them.
resource "google_storage_bucket_iam_member" "public_read" {
  bucket = google_storage_bucket.website.name
  role   = "roles/storage.legacyObjectReader"
  member = "allUsers"
}
```

In words: "on this bucket, let everyone read files."

- **`member`** is who. `allUsers` is everyone on the internet, signed in or not.
- **`role`** is what they can do. Don't let the word "legacy" put you off. The role most examples use, `roles/storage.objectViewer`, also lets everyone **list** the files, so anyone could find a file you never linked to.
- **`bucket`** is where. The rule covers this bucket only. Because it refers to the bucket, Terraform creates the bucket first.

```bash
terraform fmt
terraform apply
```

```text
google_storage_bucket_iam_member.public_read: Creating...
google_storage_bucket_iam_member.public_read: Creation complete after 7s [id=b/static-website-d3dfdd2d/roles/storage.legacyObjectReader/allUsers]

Apply complete! Resources: 1 added, 0 changed, 0 destroyed.
```

**If it fails** because of a policy, your organization probably doesn't allow public buckets. The message depends on the policy. With public access prevention, it looks like this:

```text
Error 412: The member bindings allUsers and allAuthenticatedUsers are not allowed
since public access prevention is enforced.
```

Use a personal project instead, outside that organization.

## Step 4: Test it

```bash
curl "https://storage.googleapis.com/$BUCKET/index.html"
```

```text
<!DOCTYPE html>
<html lang="en">
  ...
    <h1>Hello from Cloud Storage</h1>
```

Print the address, and open it in your browser:

```bash
echo "https://storage.googleapis.com/$BUCKET/index.html"
```

Your page is on the internet. 🎉 Now test what should **not** work. Ask for a list of the files:

```bash
curl "https://storage.googleapis.com/$BUCKET"
```

```text
<Error><Code>AccessDenied</Code><Message>Access denied.</Message><Details>Anonymous caller does not have storage.objects.list access to the Google Cloud Storage bucket. …
```

And try to delete the page. This prints only the status code:

```bash
curl -X DELETE -s -o /dev/null -w '%{http_code}\n' "https://storage.googleapis.com/$BUCKET/index.html"
```

```text
403
```

`403` means "not allowed". Everyone can read the page, and that's all they can do.

## Changes take time to show

To close the bucket, you'd remove the rule and apply. But the page may still be visible for **up to an hour**: Google keeps copies of public files, so it can send them out faster, and goes on using them until they expire.

So don't count on closing a bucket quickly. If something private ever ends up in a public one, assume that someone has read it.

The same goes for a page you change and upload again: visitors may see the old one for up to an hour. [Uploading Files with Terraform](website-upload.md) comes back to this.

## Best practices

- **Enforce public access prevention on every bucket that isn't a website.**
- **Give `allUsers` the smallest role that works**: read, not list, and never write.
- **Use a separate bucket for public files.** Everything in it is public, including what's added later.
- **Test both sides**: what should work, and what shouldn't.

## Clean up

If you're going straight on, keep everything. For a break:

```bash
terraform destroy
```

The bucket's files go with it. When you come back, run `terraform apply`, save the new name in `BUCKET`, and upload the pages again.

---

[← Static Website Project: Creating the Bucket](website-bucket.md) · [↑ Contents](../../README.md) · [Static Website Project: Configuring the Website →](website-configuration.md)
