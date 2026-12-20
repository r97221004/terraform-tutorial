# What Is Infrastructure as Code?

> Provisioning and managing infrastructure through code instead of by hand: what goes wrong with the manual way, and what changes when the infrastructure is written down.

---

**Infrastructure as Code (IaC)** means you provision and manage infrastructure by writing code, not by clicking through a console or typing commands one at a time. The code describes the infrastructure you want; a tool reads it and makes the real infrastructure match.

Before looking at what that buys you, it helps to look at how infrastructure gets built without it.

## The manual way

Without IaC, a team builds infrastructure in one of two ways:

- **The Console.** Open the Google Cloud Console, find the right page, fill in the fields, click **Create**. You need to know where every setting lives and what to type in each field.
- **The CLI.** Run `gcloud` commands, and maybe collect them into a shell script so the next person can rerun them. Better than clicking, but you need to know which commands exist, which flags each one takes, and which order to run them in.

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
    team(["👥 the team"])
    console["🖥️ Cloud Console<br/>click, fill in, create"]
    cli["⌨️ gcloud CLI<br/>commands and scripts"]
    infra["☁️ infrastructure<br/>VPC · VMs · buckets · IAM"]

    team --> console
    team --> cli
    console -->|"one change at a time"| infra
    cli -->|"one command at a time"| infra

    classDef ctrl fill:#0F172A,stroke:#2563EB,stroke-width:2px,color:#FFFFFF
    classDef tgt fill:#0F172A,stroke:#16A34A,stroke-width:2px,color:#FFFFFF
    classDef bad fill:#0F172A,stroke:#DC2626,stroke-width:2px,color:#FFFFFF
    class team ctrl
    class console,cli bad
    class infra tgt
```

Either way works for one bucket on a quiet afternoon. The trouble starts when the infrastructure grows, and when more than one person touches it. Someone changes a firewall rule in the Console. Nobody else knows, and nothing records it. A week later something breaks, and the team has to work out who changed what, when, and how to put it back.

Four problems come with building by hand:

1. **Large infrastructure is hard to reproduce.** A real project is a VPC, subnets, firewall rules, VMs, a database, service accounts, IAM grants, and more. To build a second copy, for staging, for another region, or to recover from a disaster, you need an exact record of every setting. With the manual way, that record is scattered across people's memories and old terminal history.
2. **Changes are hard to track and hard to revert.** The Console has no diff, no review, and no undo. Audit logs tell you that something changed, but not why, and not how to get back to how it was before.
3. **It's imperative, not declarative.** You have to know *how* to build each thing: which API, which command, which order. The commands describe steps, not the result, so nothing tells you what the infrastructure is supposed to look like.
4. **It's error-prone.** One step in the wrong order or one wrong value, and the mistake often surfaces only when something breaks in production.

Building by hand is quick for experiments, and the Console is still the best place to look around and learn what a service offers. It isn't a way to run infrastructure that a team depends on.

## The IaC way

With IaC, the team writes **code** that describes the end state of the infrastructure. An **IaC tool**, such as Terraform, takes that code as input and does the rest:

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
    team(["👥 the team"])
    code["📝 code in Git<br/>the end state you want"]

    subgraph tool["🛠️ IaC tool · e.g. Terraform"]
        direction TB
        check["🔄 check for changes<br/>code vs. what exists"]
        plan["🗂️ plan<br/>the operations needed"]
        apply["✅ apply<br/>after you approve"]
        check --> plan --> apply
    end

    infra["☁️ infrastructure<br/>VPC · VMs · buckets · IAM"]

    team -->|"writes, reviews"| code
    code --> check
    apply -->|"calls the cloud APIs"| infra

    classDef ctrl fill:#0F172A,stroke:#2563EB,stroke-width:2px,color:#FFFFFF
    classDef eng fill:#7B42BC,stroke:#4C1D95,stroke-width:3px,color:#FFFFFF
    classDef tgt fill:#0F172A,stroke:#16A34A,stroke-width:2px,color:#FFFFFF
    class team,code ctrl
    class check,plan,apply eng
    class infra tgt
    style tool fill:#000000,stroke:#94A3B8,color:#FFFFFF,fillStyle:solid
```

1. **Check for changes.** The tool compares the code with the infrastructure that exists now.
2. **Plan.** It works out every operation needed to close the gap: what to create, what to change, what to delete. You read the plan before anything happens.
3. **Apply.** If the plan looks right, you approve it, and the tool makes the API calls for you.

You no longer need to know the details of each cloud API. You say *what* you want, and the tool works out *how*.

### Declarative vs. imperative

That's the difference between **imperative** and **declarative**:

- **Imperative** (`gcloud`, scripts): you issue commands that each change something. _"Create this bucket"_, _"now turn on versioning"_. Running the script twice fails or creates duplicates, and you're the one who has to remember what already exists.
- **Declarative** (Terraform): you describe the end state, and the tool works out the steps. Running it twice does nothing the second time, because the world already matches.

The same bucket both ways:

```bash
# Imperative: a sequence of commands. Running them again fails with "bucket already exists".
gcloud storage buckets create gs://my-models-bucket --location=US-CENTRAL1 --uniform-bucket-level-access
gcloud storage buckets update gs://my-models-bucket --versioning
```

```hcl
# Declarative: a description of the end state. Applying it again changes nothing.
resource "google_storage_bucket" "models" {
  name                        = "my-models-bucket"
  location                    = "US-CENTRAL1"
  uniform_bucket_level_access = true

  versioning {
    enabled = true
  }
}
```

If someone later turns versioning off by hand, the `gcloud` script has no idea anything changed. Terraform notices the next time you run `plan`, and offers to turn it back on.

## What changes

Each problem with the manual way has an answer once the infrastructure is code:

| Building by hand | With Infrastructure as Code |
|---|---|
| Large infrastructure is hard to reproduce | The whole infrastructure is written down. The same code, with different inputs and its own record of what it built, makes another copy for staging, another region, or disaster recovery. [Environments](../modules/environments.md) shows how |
| Changes are hard to track and revert | The code lives in Git. Every change is a commit with an author and a message, reviewed in a pull request, and undoing one means reverting the commit and applying again. Data a change deleted, such as the files in a bucket, doesn't come back |
| Imperative: you must know every step | Declarative: you describe the end state, and the tool works out the steps |
| Error-prone configuration | Checks run before anything changes: the tool validates the code, the plan shows what will change, and you can add your own validation rules |

There's a lot happening behind "the tool works out the steps": how Terraform knows what already exists, how it orders operations, how it talks to Google Cloud. The rest of this part, and the rest of the guide, unpack it one piece at a time.

## Best practices

- **Use the Console to explore, and code to build.** Looking around in the Console is a good way to learn a service; anything you want to keep belongs in code.
- **Keep infrastructure code in Git**, and change it through reviewed pull requests like application code.
- **Write it in code from the start.** Bringing hand-built resources under IaC later is possible, with [`import`](../state/refactoring.md#import-adopt-an-existing-object), but it's more work than building them in code the first time.

---

[← Setting Up Google Cloud](../getting-started/gcp-setup.md) · [↑ Contents](../../README.md) · [Benefits of Infrastructure as Code →](benefits-of-iac.md)
