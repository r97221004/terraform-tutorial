# Static Website Project: Overview

> A public website served straight from a Cloud Storage bucket, and the requirements to try it yourself first.

---

In the last project, you ran a server to show one page. For a website whose files never change from one visitor to the next, you don't need a server at all. A **static website** is only files, such as HTML, CSS, and images, and a Cloud Storage bucket can hand them out by itself.

## What you'll build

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
    user(["🌍 your browser"])

    subgraph bucket["🪣 bucket"]
        index["📄 index.html"]
        error["📄 error.html"]
    end

    access["🔓 access rule<br/>anyone can read"]
    tf(["🛠️ Terraform"])

    user ==>|"https://"| access
    access ==> bucket
    tf -->|"creates and uploads"| bucket

    classDef ctrl fill:#0F172A,stroke:#2563EB,stroke-width:2px,color:#FFFFFF
    classDef eng fill:#7B42BC,stroke:#4C1D95,stroke-width:3px,color:#FFFFFF
    classDef tgt fill:#0F172A,stroke:#16A34A,stroke-width:2px,color:#FFFFFF
    class user,tf ctrl
    class access eng
    class index,error tgt
    style bucket fill:#1E293B,stroke:#16A34A,color:#FFFFFF,fillStyle:solid
```

There's no VPC, no firewall, and no VM to look after. The address already uses HTTPS, too.

## Desired outcome

1. A **bucket** for the website's files.
2. **Two pages** in it: `index.html`, the main page, and `error.html`, for addresses that don't exist. Upload them by hand first. At the end of the project, Terraform uploads them instead.
3. **Public access**: anyone can read the files, without signing in. They shouldn't be able to list everything in the bucket. You can make a new bucket public like this, unless your organization enforces **public access prevention**, which blocks it. If it does, use a personal project, outside that organization.
4. A **website configuration** that tells the bucket which file is the main page, and which is the error page.
5. An **output** with the website's address.
6. **The test**: open that address in a browser, and see your page.

## The two pages

Put these in a directory called `website`. Change the text if you like.

`index.html`:

```html
<!DOCTYPE html>
<html lang="en">
  <head>
    <meta charset="utf-8">
    <title>My static website</title>
  </head>
  <body>
    <h1>Hello from Cloud Storage</h1>
    <p>There's no server behind this page, only a bucket.</p>
  </body>
</html>
```

`error.html`:

```html
<!DOCTYPE html>
<html lang="en">
  <head>
    <meta charset="utf-8">
    <title>Page not found</title>
  </head>
  <body>
    <h1>Page not found</h1>
    <p>There's nothing at this address.</p>
  </body>
</html>
```

They're also in [`examples/resources/static-website/website/`](../../examples/resources/static-website/website/).

## The address

Every file in a public bucket has an address of this form:

```text
https://storage.googleapis.com/BUCKET_NAME/index.html
```

Use it in your output, with the file name at the end. The website configuration only works for a website with a domain of its own, such as `www.example.com`. You don't need to buy one: [Configuring the Website](website-configuration.md) shows how to test it without.

If you know AWS: an S3 bucket gets a separate website address, and a Cloud Storage bucket doesn't.

## Before you start

You need the project and settings from [Setting Up Google Cloud](../getting-started/gcp-setup.md#6-save-your-settings). There's no API to turn on.

> 💸 **Cost.** Practically nothing: two tiny files, and a few visits.

> ⚠️ **Public means public.** Anyone on the internet can read what's in this bucket. Use a new one, only for the website, and never put anything private in it.

## Try it yourself first

Start from an empty directory, and add one resource at a time, with a `terraform plan` after each. These pages on the Terraform Registry have what you need:

- [`google_storage_bucket`](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/storage_bucket), which also has the website configuration
- [`google_storage_bucket_iam_member`](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/storage_bucket_iam)
- [`google_storage_bucket_object`](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/storage_bucket_object)

Three hints:

- A bucket's name must be unique across all of Google Cloud. Add a [random suffix](../building-blocks/exercise-first-project.md), as in your first project.
- In Google Cloud, "anyone" is written `allUsers`.
- The role `roles/storage.legacyObjectReader` lets people read files, but not list them.

Getting stuck is fine. The next chapters build the same thing step by step:

| Chapter | Adds |
|---|---|
| [Creating the Bucket](website-bucket.md) | a place for the files |
| [Allowing Public Access](website-public-access.md) | permission for everyone to read them, and the two pages, uploaded by hand |
| [Configuring the Website](website-configuration.md) | the main page, the error page, and the address |
| [Uploading Files with Terraform](website-upload.md) | the same files, managed by Terraform instead |

---

[← VPC and VM Project: Wrap-Up and Destroying Resources](project-wrap-up.md) · [↑ Contents](../../README.md) · [Static Website Project: Creating the Bucket →](website-bucket.md)
