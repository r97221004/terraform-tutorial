# Static Website Project: Configuring the Website

> Set the bucket's main page and error page, test them without buying a domain, and let Terraform print the address.

---

Everyone can read your two pages now, but the bucket doesn't know that they're a website. It only hands out the file you ask for by name. A website does two more things:

- Open `www.example.com/`, with no file name, and you get the **main page**.
- Open an address that doesn't exist, and you get a friendly **error page**.

## Before you start

Continue in your `static-website` directory, with the pages uploaded and the bucket public. `BUCKET` needs to hold the bucket's name, so set it again if you opened a new terminal:

```bash
BUCKET=$(gcloud storage buckets list --filter="name~^static-website" --format="value(name)")
```

If you destroyed everything, run `terraform apply` first, then set `BUCKET`, then [upload the pages again](website-public-access.md#step-1-upload-the-pages-by-hand).

## How to test without a domain

Cloud Storage only uses a main page and an error page when the website has a domain of its own. You don't have one, but `curl` can pretend that you do. Ask for the main page, with no file name:

```bash
curl -H "Host: $BUCKET" http://c.storage.googleapis.com/
```

```text
<Error><Code>AccessDenied</Code><Message>Access denied.</Message></Error>
```

And for a page that doesn't exist:

```bash
curl -H "Host: $BUCKET" http://c.storage.googleapis.com/nope.html
```

```text
<Error><Code>NoSuchKey</Code><Message>The specified key does not exist.</Message></Error>
```

`c.storage.googleapis.com` is where Cloud Storage answers for websites with their own domain. `-H "Host: …"` tells it which website you want, as a browser does with every request. Here, that's your bucket's name.

It found your bucket, but there's no main page and no error page yet. Those are the two things to fix.

## Step 1: Configure the website

On Google Cloud, the website configuration is part of the bucket, not a resource of its own. Add a `website` block at the end of the bucket in `storage.tf`:

```hcl
resource "google_storage_bucket" "website" {
  # everything else stays as it is

  website {
    main_page_suffix = "index.html"
    not_found_page   = "error.html"
  }
}
```

- **`main_page_suffix`** is the file to send when the address has no file name.
- **`not_found_page`** is the file to send when the one asked for doesn't exist.

Both are only names. Terraform doesn't check that the files are in the bucket.

## Step 2: Output the address

So far, you've put the website's address together yourself. Terraform knows the bucket's name, so let it do that. Create `outputs.tf`:

```hcl
output "url" {
  description = "The website's main page."
  value       = "https://storage.googleapis.com/${google_storage_bucket.website.name}/index.html"
}
```

You could also copy the address from the Console, but a script can't. An output works for both: you read it, and a script gets it with `terraform output -raw url`.

## Step 3: Apply and test

```bash
terraform fmt
terraform apply
```

```text
  # google_storage_bucket.website will be updated in-place
  ~ resource "google_storage_bucket" "website" {
      + website {
          + main_page_suffix = "index.html"
          + not_found_page   = "error.html"
        }
    }

Plan: 0 to add, 1 to change, 0 to destroy.
```

```text
Apply complete! Resources: 0 added, 1 changed, 0 destroyed.

Outputs:

url = "https://storage.googleapis.com/static-website-d3dfdd2d/index.html"
```

It's an update in place, so your files are still there. Now the same two tests again:

```bash
curl -H "Host: $BUCKET" http://c.storage.googleapis.com/
```

```text
    <h1>Hello from Cloud Storage</h1>
```

```bash
curl -H "Host: $BUCKET" http://c.storage.googleapis.com/nope.html
```

```text
    <h1>Page not found</h1>
```

Both return the whole page; only the heading is shown here. The bucket is a website now. 🎉

Open the `url` from the output in your browser too. It shows the main page, because it has the file name in it.

## Two addresses, two behaviors

| You open | `storage.googleapis.com/BUCKET` | A domain of your own |
|---|---|---|
| `/index.html` | the main page | the main page |
| `/` | `AccessDenied` | **the main page** |
| `/nope.html` | `NoSuchKey` | **your error page** |

The first address is fine for trying things out, or for files that other pages link to. A real website needs the second.

To get there, you'd buy a domain, prove to Google that it's yours, create a bucket with the same name, such as `www.example.com`, and point the domain to `c.storage.googleapis.com`. That only gives you `http://`. For `https://`, put a load balancer in front of the bucket. This project stops before that, because both cost money.

## Best practices

- **Always set an error page.** Visitors shouldn't have to read XML.
- **Output what people and scripts need**, such as an address, so nobody has to look for it in the Console.
- **Test the address your visitors will use.** The same bucket behaves differently behind another one.

## Clean up

If you're going straight on, keep everything. For a break:

```bash
terraform destroy
```

---

[← Static Website Project: Allowing Public Access](website-public-access.md) · [↑ Contents](../../README.md) · [Static Website Project: Uploading Files with Terraform →](website-upload.md)
