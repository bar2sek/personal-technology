---
title: "Azure Platform Pipeline: Hub Networking via GitHub OIDC (Design)"
date: 2026-11-27
tags:
  - azure
  - azure/networking
  - github-actions
  - oidc
  - platform-engineering
status: in-progress
aliases:
  - "Azure Platform Pipeline"
  - "Platform Pipeline"
---

# 🏗️ Azure Platform Pipeline: Hub Networking via GitHub OIDC (Design)

> [!NOTE] Status: design, nothing built
> Decided 2026-11-24 (option B in [[418-azure-ci-rbac-and-state#🏗️ Planned: Platform Pipeline (Phase 2)|docs/418]]): Phase 2 hub networking is delivered by a **separate platform pipeline**, the way an enterprise platform team would, not from the Mac and not by the workload identities. This note is the design. The decisions marked **D1–D5** below are open until the operator picks them.

## 🎯 Goal and Scope

The pipeline deploys and maintains the **connectivity** layer, Phase 2 of [[411-azure-mini-enterprise-architecture|docs/411]] (~$1/month):

- the hub VNet and its NSGs;
- the Azure DNS zone `az.bar2sek.com` (delegated from Cloudflare);
- Private DNS zones.

**Out of scope:**
- Per-hour resources (Azure Firewall Basic, VPN Gateway, DNS Private Resolver) are Phase 6 on-demand labs with nightly teardown, in their own root and state (docs/411). See [[#Later: Phase 6 on-demand labs]].
- Spoke VNets belong to the workloads (Phase 4). See [[#Hub–spoke peering (Phase 4)]].

## 🧱 The Boundary: Pipelines Deploy, Humans Grant

The same rule as docs/416–418, now with three actors:

| Layer | Applied by | Holds |
|---|---|---|
| `bootstrap/azure`, `bootstrap/azure-governance`, `bootstrap/github` | Operator, from the Mac | Identities, OIDC trust, RBAC, policy, state accounts, repos and environments |
| **Platform pipeline** (new) | GitHub OIDC, platform identities | Hub VNet, NSGs, DNS zones, in pre-created resource groups |
| Workload pipeline (`infra-cloud-deployments`) | GitHub OIDC, workload identities | Workloads in landingzones and sandbox (Phase 4) |

> [!IMPORTANT] Invariant
> The platform pipeline never manages its own identity, role assignments, state container or GitHub environment. A merged PR can change what the hub looks like, but not what the pipeline is allowed to touch.

```mermaid
graph LR
    subgraph Mac["Operator (bootstrap/*, from the Mac)"]
        BA["bootstrap/azure<br/>platform apps + OIDC trust<br/>state container + blob roles"]
        BG["bootstrap/azure-governance<br/>hub RGs + locks<br/>RG-scope RBAC"]
        BGH["bootstrap/github<br/>platform repo, environment,<br/>variables, branch protection"]
    end
    subgraph GH["GitHub: platform repo (D1)"]
        PR["pull_request: plan"]
        MAIN["main: plan, save artifact"]
        ENV["environment platform-production<br/>(reviewer) apply saved plan"]
    end
    subgraph Azure["connectivity subscription (platform MG)"]
        RGH["rg-azure-hub-…<br/>VNet, NSGs"]
        RGD["rg-azure-dns-…<br/>public + private DNS"]
    end
    ST["CI state account<br/>container tfstate-platform"]
    PR -->|OIDC| PPL["platform-plan app<br/>Reader on hub RGs"]
    MAIN -->|OIDC| PPL
    ENV -->|OIDC| PAP["platform-apply app<br/>Network Contributor on hub RGs"]
    PPL --> RGH & RGD
    PAP --> RGH & RGD
    PPL -->|Blob Data Reader| ST
    PAP -->|Blob Data Contributor| ST
    BA -.creates.-> PPL & PAP & ST
    BG -.creates.-> RGH & RGD
    BGH -.creates.-> GH
```

## 🔑 Identities

Two new Entra apps, the same split as the workload pipeline (docs/418, "Why Split"):

| | Plan | Apply |
|---|---|---|
| Name | `app-azure-github-actions-platform-plan-prod-001` | `app-azure-github-actions-platform-apply-prod-001` |
| OIDC subjects | `pull_request`, `ref:refs/heads/main` (platform repo) | `environment:platform-production` only |
| Azure RBAC | Reader on the hub RGs (D2) | **Network Contributor** on the hub RGs (D2) |
| State | Blob Data Reader on `tfstate-platform` | Blob Data Contributor on `tfstate-platform` |

**Why Network Contributor:** it covers `Microsoft.Network/*`, which includes VNets, NSGs, route tables, public DNS zones (`dnszones`) and Private DNS zones (`privateDnsZones`). It does **not** cover:
- resource groups (`Microsoft.Resources/.../resourceGroups/write`);
- locks;
- role assignments;
- anything outside networking.

That's why the operator pre-creates the RGs and their locks (below). Widen only for a concrete resource that needs it, with a recorded reason.

## 📐 Decisions

### D1. Repository: dedicated platform repo or `infra-cloud-deployments`?

| | Dedicated repo (e.g. `infra-azure-platform`) | Same repo, second environment |
|---|---|---|
| OIDC boundary | `repo:` in the subject separates platform from workload identities completely | Any PR in the repo, workload PRs included, can mint the platform **plan** token (Reader only, but a wider audience than needed) |
| Ownership | Own branch protection, CODEOWNERS, reviewers: the platform-team vs. app-team split | One set of rules for both |
| Cost of setup | New repo in `bootstrap/github` (repo vending: a good thing to learn) | A workflow file and an environment |

**Recommendation: dedicated repo.** It's the enterprise shape and the cleanest OIDC boundary.

### D2. RBAC scope: resource groups, subscription or management group?

| Scope | Pros | Cons |
|---|---|---|
| **Hub RGs** (pre-created by the operator) | Smallest blast radius. RGs, locks and tags are human-owned. Matches subscription/landing-zone vending. | A new RG is a bootstrap change |
| Connectivity subscription | The pipeline can create its own RGs | Would need Contributor, or a custom role for RG writes; covers everything in the subscription |
| Platform connectivity MG | One grant covers future connectivity subscriptions | Widest; there is only one connectivity subscription |

**Recommendation: RG scope**, with two RGs to start: `rg-azure-hub-prod-cus-001` (network) and `rg-azure-dns-prod-cus-001` (zones). They go in `bootstrap/azure-governance`, which already decides *where* CI gets rights (`ci_rbac.tf`). It would need an `azurerm` alias for the connectivity subscription, or `azapi`.

### D3. Apply what was reviewed: saved plan or re-plan?

The workload pipeline runs `terraform apply -auto-approve` on merge, which **re-plans**. The reviewer approves a deployment, not a specific diff.

**Recommendation: saved plan.** On `main`, the plan job writes `tfplan` as a short-lived workflow artifact (1-day retention) and prints the plan to the job summary. The approver reads that summary in the `platform-production` gate. The apply job downloads the artifact and runs `terraform apply tfplan`. If the state changed in between, Terraform refuses the stale plan, which is what we want.
- The plan job on `main` runs as the **plan** identity with `-lock=false`, the same as PRs. Only the apply holds the lock.
- Plan files can embed secrets. The hub has none, but that's the reason for the 1-day retention, and a reason to keep secrets out of this root.
- Later, backport this pattern to the workload pipeline.

### D4. State: container in the CI account or a new account?

**Recommendation: new container `tfstate-platform`** in `stazutfciprodcus001`, with container-scope roles. Workload identities only hold roles on `tfstate`, so they can't read hub state, and the platform identities can't read workload state. A new account would add cost and policy work for no extra isolation.

### D5. Optional hardening: bind the OIDC subject to the workflow file

By default a subject names the repo plus `pull_request`, `ref` or `environment`. GitHub can customise the subject claim to include `job_workflow_ref` (Terraform: `github_actions_repository_oidc_subject_claim_customization_template`). The trust is then bound to one workflow file on one ref, so a new workflow added in a PR can't mint the token.

**Recommendation: yes, as a second step** after the basic pipeline works. It's a real enterprise control and changes every federated-credential subject, so it's worth doing deliberately.

## 🔗 Cross-Pipeline Dependencies

### DNS delegation from Cloudflare

The platform pipeline creates the `az.bar2sek.com` zone and outputs its 4 Azure name servers. The **Cloudflare** pipeline (`infra-cloud-deployments`) adds the matching `NS` records in `bar2sek.com`. Order:
1. Platform apply creates the zone.
2. A PR to the Cloudflare root adds the NS records (values from the platform output).
3. Verify with `dig NS az.bar2sek.com`.

The pipelines don't read each other's state; the NS values are passed by hand once. That keeps the trust boundary between repos. They rarely change, and only if the zone is recreated, which a `prevent_destroy` on the zone avoids.

### Hub–spoke peering (Phase 4)

Peering has two halves, and each side writes its own: the hub half lives in connectivity (platform pipeline), the spoke half in the workload subscription (workload pipeline). Each pipeline also needs to *reference* the other VNet. The usual enterprise answers, to decide in Phase 4:
- the platform side creates both halves, with a narrow role on the spoke VNet;
- or each side creates its own half, from an agreed list of IDs.

### Later: Phase 6 on-demand labs

The nightly teardown can't sit behind a required reviewer, or it never runs. Plan for a separate root and state, plus either:
- a second environment without reviewers whose identity can only **destroy** that root's RGs;
- or a workflow on `schedule` with a `ref:refs/heads/main` subject.

Design that with Phase 6, not now.

## 🚦 Prerequisites (operator, before the first pipeline run)

- [ ] Hierarchy settings work done and the `/` UAA elevation removed ([[001-deployment-journal|journal]], Milestone 46 "Next").
- [ ] `Microsoft.Network` registered on the connectivity subscription. The pipeline runs with `resource_provider_registrations = "none"`, like the workload one, so it can't register providers itself.
- [ ] D1–D5 decided.

## 🛠️ Build Order (once decided)

1. `bootstrap/github`: the platform repo, `platform-production` environment (owner as reviewer, no admin bypass), repo/env variables (`AZURE_CLIENT_ID` plan/apply, tenant, connectivity subscription), branch protection.
2. `bootstrap/azure`: the two apps, service principals and federated credentials, the `tfstate-platform` container and its two blob roles. The repo's immutable ID goes in `locals.tf`, like `github_repo_immutable`.
3. `bootstrap/azure-governance`: the hub RGs with `CanNotDelete` locks and the RG-scope Reader / Network Contributor grants.
4. Platform repo: the Terraform root (backend `tfstate-platform`), workflow (PR plan, main plan + artifact, gated apply of the saved plan), and an initial **empty** hub (an RG data source only), to prove the pipeline end to end before any network exists.
5. First real change through the pipeline: the hub VNet.

Steps 1–3 are human applies from the Mac. Step 4 is your first hands-on write: the workflow and root are a good piece to write yourself, with review.

## 🔗 Related

- [[418-azure-ci-rbac-and-state|418 - Azure CI RBAC & State]] (workload pipeline, the pattern this copies)
- [[411-azure-mini-enterprise-architecture|411 - Azure Mini-Enterprise Architecture]] (phase plan)
- [[416-azure-management-groups-and-policy|416 - Management Groups & Policy]]
- [[409-github-cloud-oidc-gitops|409 - GitHub Actions Multi-Cloud OIDC]]
