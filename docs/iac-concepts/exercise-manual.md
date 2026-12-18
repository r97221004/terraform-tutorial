# Exercise: Creating Infrastructure Manually

> Build a small network by hand in the Google Cloud Console, and count the pages, fields, and values it takes.

---

The last two chapters made the case for Infrastructure as Code in words. This one makes it with your hands. You'll build a basic network by clicking through the Console; the [next chapter](exercise-terraform.md) builds the same network with Terraform. The network is small on purpose: one VPC, two subnets, outbound internet access for one of them. Even so, watch how many pages, fields, and values the manual way takes.

## Before you start

You need a **Google Cloud account with billing enabled**, and a project to work in. This exercise uses only the Console, so you don't need the gcloud CLI yet.

1. Create a project for this guide at [console.cloud.google.com/projectcreate](https://console.cloud.google.com/projectcreate), and make sure it's selected in the project picker at the top of the Console.
2. Link it to your billing account if the Console asks.
3. Set a **budget alert** under **Billing → Budgets & alerts**, before you create anything. It only warns you; it doesn't stop spending.

[Connecting to GCP](../state/google-provider.md#3-prep-create-a-sandbox-project) in Part 4 does the same setup with the command line, and explains each step. If you create the project now, use it there too.

> 💸 **Cost.** A VPC, subnets, and routes are free. Cloud NAT bills per VM that uses it and for the data it processes, so with no VMs this exercise costs next to nothing. Delete everything at the end anyway: see [Clean up](#clean-up).

## What you'll build

```mermaid
---
config:
  look: handDrawn
  theme: default
  themeVariables:
    fontFamily: '"Comic Sans MS", "Comic Sans", "Segoe Print", "Bradley Hand", cursive'
    clusterBkg: '#FAFAFA'
    clusterBorder: '#94A3B8'
    lineColor: '#64748B'
    edgeLabelBackground: '#475569'
  themeCSS: |
    .edgeLabel, .edgeLabel p, .edgeLabel span { color: #FFFFFF !important; }
---
flowchart LR
    internet(["🌍 internet"])

    subgraph vpc["🌐 demo-vpc · custom mode"]
        direction TB
        route["🧭 default route 0.0.0.0/0<br/>→ default internet gateway<br/>created for you"]

        subgraph region["📍 us-central1"]
            direction TB
            pub["🟢 public-subnet<br/>10.0.0.0/24<br/>VMs with an external IP"]
            priv["🔒 private-subnet<br/>10.0.1.0/24<br/>VMs with no external IP"]
            nat["🔁 Cloud Router + Cloud NAT<br/>demo-router · demo-nat<br/>only for private-subnet"]
        end
    end

    pub <==>|"in and out,<br/>firewall permitting"| internet
    priv -->|"outbound only"| nat
    nat --> internet

    classDef ctrl fill:#0F172A,stroke:#2563EB,stroke-width:2px,color:#FFFFFF
    classDef eng fill:#7B42BC,stroke:#4C1D95,stroke-width:3px,color:#FFFFFF
    classDef tgt fill:#0F172A,stroke:#16A34A,stroke-width:2px,color:#FFFFFF
    class internet ctrl
    class nat,route eng
    class pub,priv tgt
    style vpc fill:#1E293B,stroke:#334155,color:#F1F5F9,fillStyle:solid
    style region fill:#000000,stroke:#94A3B8,color:#FFFFFF,fillStyle:solid
```

| Piece | What it does |
|---|---|
| **VPC network** `demo-vpc` | your own private network, isolated from every other Google Cloud customer. A VPC in GCP is **global**: one network spans every region |
| **Subnet** `public-subnet`, `10.0.0.0/24` | a range of IP addresses in one region, for machines that should be reachable from the internet |
| **Subnet** `private-subnet`, `10.0.1.0/24` | a second range, for machines that should never be reachable from the internet |
| **Cloud Router** `demo-router` and **Cloud NAT** `demo-nat` | let machines in `private-subnet` reach the internet, for updates and downloads, without letting the internet reach them |

### Public and private on GCP

If you know AWS, you'd expect an internet gateway, and a route table that makes one subnet public. GCP works differently:

| | AWS | GCP |
|---|---|---|
| Route to the internet | you create an internet gateway, attach it, and add a route to it | every VPC gets a default route `0.0.0.0/0` to the **default internet gateway**, created for you |
| What makes something public | the subnet: its route table has a route to the internet gateway | the **VM**: it has an external IP address, and a firewall rule lets traffic in |
| Outbound only, for private machines | a NAT gateway in a public subnet | **Cloud NAT**, on a Cloud Router, for the subnets you choose |

So on GCP, "public subnet" and "private subnet" are a convention, not a setting. Both subnets are created the same way. What keeps `private-subnet` private is a rule you follow: VMs there get no external IP. Cloud NAT gives them outbound access only. Real projects back the rule with an [Organization Policy](https://cloud.google.com/resource-manager/docs/organization-policy/org-policy-constraints) that forbids external IPs, but that needs an organization, so this exercise doesn't use one.

## Build it in the Console

The Console changes its layout from time to time. If a field has moved, look for the same name nearby.

### 1. Create the VPC and both subnets

1. In the top search bar, type **VPC networks** and open it. If it asks you to enable the **Compute Engine API**, enable it and wait a minute: every networking resource belongs to that API.
2. Notice the network called **`default`**, with a subnet in every region. Google creates it in new projects. You won't use it: its subnets are created automatically, and it comes with firewall rules that let SSH and RDP in from anywhere.
3. Click **Create VPC network**.
4. **Name**: `demo-vpc`.
5. **Subnet creation mode**: **Custom**, so you decide every subnet and range yourself.
6. Under **New subnet**, fill in the first subnet:

   | Field | Value |
   |---|---|
   | Name | `public-subnet` |
   | Region | `us-central1` |
   | IP stack type | IPv4 (single-stack) |
   | IPv4 range | `10.0.0.0/24` |
   | Private Google Access | Off |

   `/24` means the first 24 bits are fixed: addresses `10.0.0.0` to `10.0.0.255`, 256 in all (GCP reserves four of them in every subnet).

7. Click **Done**, then **Add subnet**, and fill in the second:

   | Field | Value |
   |---|---|
   | Name | `private-subnet` |
   | Region | `us-central1` |
   | IP stack type | IPv4 (single-stack) |
   | IPv4 range | `10.0.1.0/24` |
   | Private Google Access | **On** |

   The range is `10.0.1.0/24`, not `10.0.0.0/24`: two subnets in one VPC can't overlap. **Private Google Access** lets machines with no external IP reach Google APIs, such as Cloud Storage, without Cloud NAT.

8. Under **Firewall rules**, leave every suggested rule **unchecked**. You'll add no firewall rules in this exercise, so nothing can reach this network from outside.
9. Leave **Dynamic routing mode** as **Regional**, and click **Create**.

### 2. Look at the routes you didn't create

Open `demo-vpc`, and go to its **Routes** tab. You created no routes, but there are three:

| Destination | Next hop | Why it's there |
|---|---|---|
| `10.0.0.0/24` | `demo-vpc` | a **subnet route**: traffic to `public-subnet` stays inside the network |
| `10.0.1.0/24` | `demo-vpc` | the same, for `private-subnet` |
| `0.0.0.0/0` | **default internet gateway** | the **default route**: anything else goes to the internet |

That last route applies to the whole VPC, both subnets included. It's why there's no gateway to create, and why "public" on GCP depends on the VM, not the subnet.

### 3. Give the private subnet a way out: Cloud NAT

A VM in `private-subnet` has no external IP, and the default internet gateway only carries traffic for VMs that have one. So the default route alone doesn't get it to the internet. Cloud NAT gives it a shared address for outbound traffic.

1. In the search bar, type **Cloud NAT** and open it. Click **Create Cloud NAT gateway**.
2. **Gateway name**: `demo-nat`.
3. **NAT type**: **Public**, for traffic to the internet. (Private NAT is for traffic between networks, and isn't needed here.)
4. **Network**: `demo-vpc`. **Region**: `us-central1`.
5. **Cloud Router**: choose **Create new router**, name it `demo-router`, and click **Create**. Cloud NAT runs on a Cloud Router, so you need one even though nothing else uses it.
6. **Source endpoint type**: VM instances (the default).
7. **Cloud NAT mapping**, **Source**: choose **Custom**, then under **Subnets** select only **`private-subnet`**, with its primary range. The default, all subnets, would also give outbound NAT to `public-subnet`, which doesn't need it.
8. **Cloud NAT IP addresses**: **Automatic**.
9. Click **Create**.

### 4. Check what you built

- **VPC networks → `demo-vpc` → Subnets**: two subnets in `us-central1`, `10.0.0.0/24` with Private Google Access off and `10.0.1.0/24` with it on.
- **Routes**: the three routes from step 2.
- **Cloud NAT**: `demo-nat`, status **Running**, on `demo-router`, for `private-subnet` only.
- **Firewall**: no rules for `demo-vpc`. (The rules you see belong to the `default` network.)

### What it took

A network with two subnets and outbound NAT, nothing running in it, and it took:

- **Five screens** of the Console: the VPC network form with its two subnets, the network's Routes tab, the Cloud NAT form, the Cloud Router form opened from inside it, and the pages you checked at the end.
- **About twenty fields**, each with a value you had to know: two ranges that mustn't overlap, the same network and the same region chosen again on a second page, a mode, a NAT type, and a few defaults that were right to keep and a few that weren't.
- **One rule kept in your head**: no external IPs in `private-subnet`. Nothing in what you built writes it down.

Now ask the questions from [What Is Infrastructure as Code?](what-is-iac.md#the-manual-way):

- Your team needs the same network in `europe-west1`. What do you hand them? Screenshots?
- A teammate turns Private Google Access off next week. Who notices, and how do you find out who did it, and what it was before?
- How do you delete exactly this, and nothing else, when you're done?

## Best practices

- **Use custom-mode VPCs.** Auto mode, and the `default` network, create a subnet in every region with ranges you didn't choose.
- **Plan IP ranges before you create subnets**, so they never overlap, including with networks you'll connect later.
- **Decide public and private per VM**, and give machines that don't need to be reached no external IP.
- **Use Cloud NAT for outbound-only access**, scoped to the subnets that need it, and Private Google Access for Google APIs.
- **Do it by hand once to learn it, then write it down as code.**

## Clean up

Delete everything before the next chapter: it creates a network with the same names, and its apply fails if `demo-vpc` or `demo-nat` already exists. Delete in the reverse order of creation. A VPC can't be deleted while anything still uses it.

1. **Cloud NAT**: select `demo-nat`, click **Delete**.
2. **Cloud Router** (search for **Cloud Routers**): select `demo-router`, click **Delete**.
3. **VPC networks**: open `demo-vpc`, click **Delete VPC network**. Its subnets and subnet routes are deleted with it; if the Console refuses, delete the two subnets first from the **Subnets** tab.

Keep the project: the next chapter builds the network again in it, with Terraform, and the rest of the guide uses it too.

---

[← Benefits of Infrastructure as Code](benefits-of-iac.md) · [↑ Contents](../../README.md) · [Exercise: Creating Infrastructure with Terraform →](exercise-terraform.md)
