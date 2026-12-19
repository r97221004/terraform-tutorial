# Benefits of Infrastructure as Code

> Seven things you get once your infrastructure is code: lower cost, reliability, consistency, a better deployment process, fewer mistakes, security you can check, and infrastructure that documents itself.

---

[What Is Infrastructure as Code?](what-is-iac.md) showed what goes wrong when infrastructure is built by hand, and how IaC fixes it. This chapter goes the other way: what a team gains, day to day, once the infrastructure is code. There are seven benefits, and they all come from three facts: the infrastructure is **written down**, a **tool** applies it, and the code lives in **Git**.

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
    written["📝 written down<br/>the code describes<br/>the end state"]
    tool["🛠️ a tool applies it<br/>plan, then apply"]
    git["🌿 it lives in Git<br/>commits, reviews, CI/CD"]

    cost["💰 1. cost"]
    rel["🔁 2. reliability"]
    cons["📐 3. consistency<br/>and scalability"]
    deploy["🚀 4. deployment<br/>process"]
    err["🧯 5. fewer<br/>human errors"]
    sec["🔐 6. security"]
    doc["📖 7. self-documenting"]

    written --> cost
    written --> cons
    written --> err
    written --> sec
    written --> doc
    tool --> cost
    tool --> rel
    tool --> deploy
    tool --> err
    git --> deploy
    git --> sec
    git --> doc

    classDef ctrl fill:#0F172A,stroke:#2563EB,stroke-width:2px,color:#FFFFFF
    classDef eng fill:#7B42BC,stroke:#4C1D95,stroke-width:3px,color:#FFFFFF
    classDef tgt fill:#0F172A,stroke:#16A34A,stroke-width:2px,color:#FFFFFF
    class written,tool,git eng
    class cost,rel,cons,deploy,err,sec,doc tgt
```

| Benefit | In one line |
|---|---|
| [Better cost management](#1-better-cost-management) | build it when you need it, destroy it when you don't, and label everything |
| [Improved reliability](#2-improved-reliability) | the same tool makes the same changes the same way, and checks values first |
| [Consistency and scalability](#3-consistency-and-scalability) | copy the same structure as often as you need; change a number to scale |
| [A better deployment process](#4-a-better-deployment-process) | infrastructure changes go through CI/CD like application code, and drift gets caught |
| [Fewer human errors](#5-fewer-human-errors) | a plan to review, references instead of copied values, your own checks, guards against deletion |
| [Security you can check](#6-security-you-can-check) | security rules as checks, secure shared modules, IAM in code, scanners |
| [Self-documenting infrastructure](#7-self-documenting-infrastructure) | the code says what exists; the tool lists it; CI keeps the history |

Several of these mention features you haven't met yet, such as modules, `count`, and `lifecycle`. Each one links to the chapter that covers it. For now, the point is what they make possible.

## 1. Better cost management

- **Create and destroy on demand.** When the whole environment is code, one command builds it and one command removes it. A team can give each developer a dev environment in the morning and destroy it in the evening, so nothing bills overnight. This matters most for resources that cost money just by existing: the GKE cluster in Part 10 bills by the hour even when nothing runs on it.
- **People's time goes further.** Work that used to mean an afternoon of clicking is now a reviewed change and a pipeline run. The people who maintain infrastructure spend their time on design, not on repeating steps.
- **Labels everywhere, by rule.** GCP calls them **labels** (AWS calls them tags): key-value pairs such as `team = "ml"` or `env = "dev"` that show up in the billing export. In code, you set them once and apply them to every resource, and you can require them, so nothing this code creates goes without its `team` label. [Labeling everything](../gcp-foundations/projects-and-apis.md#labeling-everything) shows how.
- **You know what you're paying for.** Labels, together with the tool's own list of what it manages, tell you which resources belong to which project, and what that project costs.

One caveat: destroying an environment deletes its data too. Keep what you can't recreate, such as databases and buckets of results, out of the configurations you destroy every night.

## 2. Improved reliability

- **Consistent behavior.** Given the same code and the same starting point, a mature IaC tool makes the same changes, in the right order, every time. A person following a runbook can skip a step; the tool doesn't.
- **One process, wherever it runs.** You can run the same tool from your laptop, from a CI/CD pipeline ([section 4](#4-a-better-deployment-process)), or from another system through an API. The steps are the same in each place, so a deployment doesn't depend on who runs it.
- **Values checked before deploying.** Before it changes anything, the tool checks the configuration: a required argument that's missing, or a value of the wrong type, stops the run at plan time instead of halfway through a deployment. Not everything can be checked in advance, though. A bucket name someone else already took, a quota you've used up, or a machine type the zone doesn't offer only fails when the tool calls the API, during apply.

## 3. Consistency and scalability

- **The same structure, many times.** Code can be run again. Build the same network, cluster, and buckets for a second team or a second region, with the same structure, and only the inputs changed.
- **Reusable modules.** A **module** packages a piece of infrastructure, such as a VPC with its subnets and firewall rules, behind a few inputs. Publish it inside your company or publicly, and every team builds that piece the same way. [Writing Modules](../modules/writing-modules.md) and [Using Registry Modules](../modules/registry-modules.md) cover both sides.
- **Environments from the same code.** dev and prod come from the same modules with different inputs, such as smaller machines in dev, so they don't quietly drift apart. [Environments](../modules/environments.md) builds this.
- **Scale by changing a number.** Need five buckets instead of three, or one per team? Change a count or add an entry to a list, and the tool creates the difference. [`count` and `for_each`](../core-language/meta-arguments.md#count-or-for_each) cover this.

## 4. A better deployment process

- **Automation.** Deploying a change is running the tool, not following a checklist. That saves time, and it saves the mistakes that come with doing things by hand.
- **Part of CI/CD.** Infrastructure changes go through the same pipeline as application code. A pull request triggers a plan for reviewers to read; merging it triggers the apply. Infrastructure stops being a separate, manual task, and nobody needs to change production by hand. Part 11 builds this in [CI/CD with GitHub Actions](../team-workflow/ci-cd.md).
- **Drift gets caught.** **Drift** is when the real infrastructure no longer matches the code, because someone changed it outside the tool: a firewall rule edited in the Console, a label removed with `gcloud`. The next time the tool runs a plan, it compares the code with what exists, shows the difference, and an apply changes it back to what the code says. [State & Drift](../state/state-basics.md#drift) shows it happening. Two limits:
  - **Only when the tool runs.** Drift isn't caught the moment it happens, which is why teams run a plan on a schedule.
  - **Only what the tool manages.** A VM someone creates by hand isn't in the code, so it never shows up in any plan.
- **Changes can be undone.** Every change is a commit. When one causes a problem, revert the commit and apply again. Data the change deleted, such as the objects in a bucket, doesn't come back that way.

## 5. Fewer human errors

- **A plan to review.** Before changing anything, the tool shows every create, update, and delete it's about to make. You check that it's what you meant before approving it.
- **References instead of copied values.** In code, one resource can refer to another by name: the VM uses the subnet's ID, the IAM grant uses the service account's email. You never copy an ID out of the Console and paste it somewhere else, so there's no copy to get wrong, or to go stale when the original changes.
- **Your own checks.** Beyond the built-in checks in [section 2](#2-improved-reliability), you can write rules of your own, such as "the region must start with `us-`" or "this disk must be at least 50 GB", and the tool enforces them on every run. See [Validation rules](../core-language/variables-and-outputs.md#validation-rules) and [`precondition` and `postcondition`](../core-language/meta-arguments.md#precondition-and-postcondition-assumptions-checked).
- **Guards against deletion.** You can mark critical resources, such as the bucket that holds your state or a production database, so the tool refuses to delete them. See [`prevent_destroy`](../core-language/meta-arguments.md#prevent_destroy-a-guard-against-deletion).

## 6. Security you can check

- **Security rules as checks.** The checks from [section 5](#5-fewer-human-errors) can enforce security rules too: every bucket must block public access, every VM must boot from an image your security team approved. A change that breaks a rule fails before anything is created. These checks cover only changes made through the code. To stop everyone, by any route, GCP enforces rules like these in the cloud itself, with [Organization Policies](https://cloud.google.com/resource-manager/docs/organization-policy/overview).
- **Secure shared modules.** A team that owns a piece of infrastructure, such as the network, can focus on making its module secure: private subnets, tight firewall rules, logging on. Every team that uses the module gets those settings without having to know them.
- **IAM in code.** Service accounts, roles, and who has which role are resources like any other. Every permission change is a reviewed commit, and you can read the code to answer "who can do what" for everything it manages. Part 7 covers this in [IAM & Service Accounts](../gcp-foundations/iam.md).
- **Scanners.** Because the infrastructure is text, security tools can read it and flag problems, such as a firewall rule open to the whole internet, before anything is deployed. [Security Scanning](../team-workflow/security-scanning.md) runs two of them.

## 7. Self-documenting infrastructure

- **The code is the documentation.** Read the code and you know what it deployed and how it's connected. A wiki page describing the network goes out of date the day someone changes the network; the code is what built it. Two things the code won't tell you: changes someone made by hand, until the next plan shows the drift, and resources created outside the code altogether.
- **The tool can list what it manages.** Terraform can list every resource a configuration created, with its details, without you opening the Console. [Inspecting state](../state/state-basics.md#inspecting-state) shows the commands.
- **Run logs.** When the tool runs in CI/CD, every plan and apply is logged and kept for a while. When something goes wrong, you can see exactly what changed, when, and from which commit.

These benefits are why IaC is now the standard way to manage infrastructure. The next two chapters let you see the difference for yourself: you'll build the same network twice, once by hand and once with Terraform.

## Best practices

- **Label every resource** with at least the team, the environment, and the application, and make the labels required.
- **Destroy dev environments when nobody's using them**, and keep data you can't recreate out of configurations you destroy.
- **Let CI/CD apply changes**, and keep manual applies for emergencies.
- **Run a plan on a schedule** to catch drift early.
- **Write security rules as checks** that run before deploy, and back the critical ones with Organization Policies.

---

[← What Is Infrastructure as Code?](what-is-iac.md) · [↑ Contents](../../README.md) · [Exercise: Creating Infrastructure Manually →](exercise-manual.md)
