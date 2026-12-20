# VPC and VM Project: Overview

> What you'll build over the next chapters: a network of your own, and a VM in it serving a web page with NGINX. Try it yourself first.

---

The last three chapters covered how resources work. This project puts them together: by the end, you'll open a browser and see a page from a web server you built entirely with Terraform. The server runs **NGINX**, a popular open-source web server.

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

    subgraph vpc["🌐 VPC"]
        route["🧭 route 0.0.0.0/0<br/>to the default internet gateway"]
        fw["🧱 firewall rule<br/>allow tcp 80 and 443"]
        subgraph subnet["🟢 public subnet · 10.0.0.0/24"]
            vm["🖥️ VM running NGINX<br/>with an external IP"]
        end
    end

    user ==>|"http://‹external IP›"| fw
    fw ==> vm
    vm -->|"replies, downloads"| route
    route --> user

    classDef ctrl fill:#0F172A,stroke:#2563EB,stroke-width:2px,color:#FFFFFF
    classDef eng fill:#7B42BC,stroke:#4C1D95,stroke-width:3px,color:#FFFFFF
    classDef tgt fill:#0F172A,stroke:#16A34A,stroke-width:2px,color:#FFFFFF
    class user ctrl
    class fw,route eng
    class vm tgt
    style vpc fill:#000000,stroke:#94A3B8,color:#FFFFFF,fillStyle:solid
    style subnet fill:#1E293B,stroke:#16A34A,color:#FFFFFF,fillStyle:solid
```

For a browser to reach the VM, three things must all be in place:

- **An external IP** on the VM, so there's an address to connect to.
- **A firewall rule** that lets web traffic in. Without one, a VPC you create blocks everything from outside.
- **A route** to the internet, so the VM's replies can get out.

If you know AWS, the parts look a little different here: [Public and private on GCP](../iac-concepts/exercise-manual.md#public-and-private-on-gcp) compares them.

## Desired outcome

1. A **VPC** in custom mode, so it has only the subnets you create.
2. A **public subnet** in it, with the range `10.0.0.0/24`. For practice, you can add a private one too; nothing in the project uses it.
3. A **route** from the VPC to the default internet gateway. Google Cloud adds one to every new VPC, so you get this without writing anything. [Routing to the Internet](project-internet-route.md) replaces it with one of your own, to show what it does.
4. A **firewall rule** that allows HTTP (port 80) and HTTPS (port 443) from anywhere, only to VMs with a certain network tag.
5. A **VM** in the public subnet, with that tag and an external IP, that installs NGINX when it starts.
6. **Common labels** on every resource that supports them, written only once.
7. **The test**: open `http://` and the VM's external IP in a browser, and see NGINX's welcome page. At the very end, you replace it with a page of your own.

Use `http://`, not `https://`. The firewall lets both through, but HTTPS also needs a certificate, which this project doesn't set up.

## Before you start

You need the project and settings from [Setting Up Google Cloud](../getting-started/gcp-setup.md#6-save-your-settings), and the Compute Engine API. If you've done the earlier exercises it's already on, and running this again does no harm:

```bash
gcloud services enable compute.googleapis.com
```

> 💸 **Cost.** The network is free. The VM is an `e2-micro`, which the [free tier](https://cloud.google.com/free/docs/free-cloud-features#compute) covers in `us-central1`; its external IP costs about $0.005 an hour. Run `terraform destroy` whenever you stop for the day: the code brings everything back.

## Try it yourself first

You've seen most of the pieces already, so try to build it before reading on. Start from an empty directory, and add one resource at a time, with a `terraform plan` after each. These pages on the Terraform Registry have what you need:

- [`google_compute_network`](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/compute_network)
- [`google_compute_subnetwork`](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/compute_subnetwork)
- [`google_compute_route`](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/compute_route)
- [`google_compute_firewall`](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/compute_firewall)
- [`google_compute_instance`](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/compute_instance)

Two hints for the VM: use an Ubuntu image, `ubuntu-os-cloud/ubuntu-2404-lts-amd64`, and install NGINX with the `metadata_startup_script` argument. It holds a shell script that Google Cloud runs as root when the VM boots.

Getting stuck is fine. The next chapters build the same thing step by step:

| Chapter | Adds |
|---|---|
| [Launching the VPC and Subnet](project-vpc-subnet.md) | the network |
| [Routing to the Internet](project-internet-route.md) | the way out |
| [Extracting Common Labels](project-common-labels.md) | labels, written once |
| [Launching the VM](project-vm.md) | the server |
| [Understanding Firewall Rules](project-understanding-firewall.md) | why the server can't be reached yet |
| [Creating Custom Firewall Rules](project-custom-firewall.md) | the way in |
| [Deploying NGINX](project-nginx.md) | the web page |
| [Wrap-Up and Destroying Resources](project-wrap-up.md) | a review, and cleaning up |

---

[← Introduction to Meta-Arguments](intro-meta-arguments.md) · [↑ Contents](../../README.md) · [VPC and VM Project: Launching the VPC and Subnet →](project-vpc-subnet.md)
