# VPC and VM Project: Creating Custom Firewall Rules

> Let web traffic in with a rule of your own, connect it to the VM with a network tag, and read what a failed connection tells you.

---

[The last chapter](project-understanding-firewall.md) explained why nobody can reach your VM: the VPC denies every incoming connection until a rule allows it. Now you write that rule. It opens two ports, to web servers only:

- **80**, for HTTP, which this project uses.
- **443**, for HTTPS. Nothing will answer on it here, because HTTPS needs a certificate, but a real website would use it. In fact, a real website would serve its pages only over HTTPS.

## Before you start

You need the VM running. If you removed it, delete the `/*` and `*/` from `compute.tf`, and run `terraform apply`. Then save its external IP, which the tests below use:

```bash
IP=$(gcloud compute instances describe nginx-web --zone="$TF_VAR_region-a" \
  --format="value(networkInterfaces[0].accessConfigs[0].natIP)")
curl --max-time 10 "http://$IP"
```

```text
curl: (28) Connection timed out after 10000 milliseconds
```

## Step 1: Name the tag

A network tag has to be the same word in two places, on the rule and on the VM. If one has a typo, nothing complains; the rule just doesn't apply. So write it once, in `locals.tf`:

```hcl
locals {
  common_labels = {
    project    = "nginx"
    managed-by = "terraform"
  }

  # The network tag that ties the firewall rule to the VM.
  web_tag = "web"
}
```

## Step 2: Write the rule

At the end of `networking.tf`:

```hcl
resource "google_compute_firewall" "web" {
  name          = "nginx-allow-web"
  description   = "HTTP and HTTPS from anywhere to web servers. Managed by Terraform."
  network       = google_compute_network.main.id
  source_ranges = ["0.0.0.0/0"]
  target_tags   = [local.web_tag]

  allow {
    protocol = "tcp"
    ports    = ["80", "443"]
  }
}
```

In words: "from anywhere, to VMs tagged `web`, allow TCP on ports 80 and 443."

- **`source_ranges = ["0.0.0.0/0"]`** is right here, because a website is for everyone. For almost anything else, it's a mistake.
- **One rule can open several ports.** On AWS, each would be a rule of its own inside a security group.
- **Port 22, for SSH, isn't here**, because you don't need to log in to this VM. When you do need to, there are safer ways than opening it to the internet, such as [Identity-Aware Proxy](../gcp-services/networking.md#firewall-rules).

```bash
terraform fmt
terraform apply
```

```text
google_compute_firewall.web: Creation complete after 13s

Apply complete! Resources: 1 added, 0 changed, 0 destroyed.
```

Try again:

```bash
curl --max-time 10 "http://$IP"
```

```text
curl: (28) Connection timed out after 10000 milliseconds
```

Still nothing. The rule is there, but it's for VMs tagged `web`, and yours has no tag yet.

## Step 3: Tag the VM

In `compute.tf`, add the `tags` line:

```hcl
resource "google_compute_instance" "web" {
  name         = "nginx-web"
  machine_type = "e2-micro"
  zone         = "${var.region}-a"
  tags         = [local.web_tag]
  labels       = merge(local.common_labels, { role = "web-server" })

  # boot_disk and network_interface stay as they are
}
```

```bash
terraform apply
```

```text
  # google_compute_instance.web will be updated in-place
  ~ resource "google_compute_instance" "web" {
      ~ tags                       = [
          + "web",
        ]
    }

Plan: 0 to add, 1 to change, 0 to destroy.
```

`updated in-place`: the VM keeps running, with the same disk and the same IP. Network tags can change at any time.

## Step 4: Read the new error

```bash
curl --max-time 10 "http://$IP"
```

```text
curl: (7) Failed to connect to 203.0.113.10 port 80 after 222 ms: Couldn't connect to server
```

It still fails, but **differently**, and the difference is good news:

| What you see | How fast | What happened |
|---|---|---|
| `Connection timed out` | after the full 10 seconds | nothing answered. Here, the firewall dropped the request, and the VM never saw it |
| `Failed to connect` | right away | the request reached the VM, and the VM said no: nothing is listening on that port |

Some versions of `curl` say `Connection refused` instead of `Failed to connect`. It means the same.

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
    c80(["🌍 curl, port 80"])
    c22(["🌍 curl, port 22"])
    fw["🧱 firewall<br/>nginx-allow-web"]
    vm["🖥️ nginx-web<br/>no web server yet"]
    drop["🕳️ dropped<br/>timed out"]

    c80 ==> fw
    c22 ==> fw
    fw ==>|"✅ port 80, tag web"| vm
    fw -.->|"❌ no rule for 22"| drop
    vm -.->|"failed to connect"| c80

    classDef ctrl fill:#0F172A,stroke:#2563EB,stroke-width:2px,color:#FFFFFF
    classDef eng fill:#7B42BC,stroke:#4C1D95,stroke-width:3px,color:#FFFFFF
    classDef tgt fill:#0F172A,stroke:#16A34A,stroke-width:2px,color:#FFFFFF
    classDef bad fill:#0F172A,stroke:#DC2626,stroke-width:2px,color:#FFFFFF
    class c80,c22 ctrl
    class fw eng
    class vm tgt
    class drop bad
```

See both at once by trying a port you didn't open:

```bash
curl --max-time 10 "http://$IP:22"
```

```text
curl: (28) Connection timed out after 10000 milliseconds
```

This is worth remembering whenever you can't connect to a server:

- **A quick failure** means the network is fine. Look at the server: is the program running, and on the right port?
- **A timeout** usually means a firewall. Check the rule, and the tag on the VM. If both are right, check that the VM really started: one that never booted [doesn't answer either](project-vm.md#when-running-isnt-running), so it looks the same from outside.

You have a quick failure, so the network part is done. All that's missing is something to answer, and that's the next chapter.

## Best practices

- **Use `0.0.0.0/0` only for ports that are meant for the public.** Never for SSH or a database.
- **Write a network tag once**, as a local, and use it on both sides.
- **Test a rule from outside**, for what it should allow and for something it shouldn't.

## Clean up

If you're going straight on, keep everything. For a break, [remove just the VM](project-vm.md#clean-up); firewall rules cost nothing. When you bring the VM back, its external IP may be different, so save it in `IP` again.

---

[← VPC and VM Project: Understanding Firewall Rules](project-understanding-firewall.md) · [↑ Contents](../../README.md) · [VPC and VM Project: Deploying NGINX →](project-nginx.md)
