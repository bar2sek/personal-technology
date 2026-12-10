---
title: "AWS Mini Enterprise: Low-Cost Control Tower & AFT Architecture"
date: 2026-12-08
tags:
  - aws
  - aws/landing-zone
  - aws/control-tower
  - aws/aft
  - aws/governance
  - terraform
  - finops
status: in-progress
aliases:
  - "AWS Mini Enterprise"
  - "AWS Lab Architecture"
---

# 🏢 AWS Mini Enterprise: Low-Cost Control Tower & AFT Architecture

An always-on AWS "home-prod" foundation that complements the on-premises Talos Kubernetes cluster and is **maintained over time** under a **hard $10/month baseline budget**. It builds a realistic multi-account AWS Control Tower and Account Factory for Terraform (AFT) estate—one understood piece at a time—while keeping hourly-billed networking and compute strictly isolated in disposable on-demand lab roots.

> [!IMPORTANT] Cost rule
> AWS Budgets and Cost Anomaly Detection are deployed **before** anything else (Phase 0). Always-on baseline governance and account vending must stay **under $10/month** (targeting ~$2.00–$6.50/month). Anything billed per hour (NAT Gateways, Transit Gateways, Network Firewall, VPN, VPC Interface Endpoints) lives in separate disposable Terraform roots in the sandbox account and is destroyed after each lab session.

---

## ☁️ Cloud Placement Policy Update (2026-12-08)

*Supersedes the "Azure wins the tie" emphasis in [[411-azure-mini-enterprise-architecture|docs/411]].*

> [!IMPORTANT] The rule
> 1. **New cloud learning and foundational builds go AWS-first.** Daily infrastructure work, certification goals (`SAA-C03` → `SAP-C02`), and homelab cloud governance all point in one direction.
> 2. **Existing Azure Phase 0–1 estate stays parked as-is (~$0.05/month).** What was built in [[411-azure-mini-enterprise-architecture|docs/411]] (budgets, anomaly alerts, admin/CI state, management groups, cost-safe policy baseline, and CI OIDC RBAC) remains clean, documented, and intact—not torn down. Azure Phases 2–9 are paused.
> 3. **Existing AWS workloads stay in AWS.** The Object-Locked S3 backup bucket (`bootstrap/aws/backups.tf`), Terraform state (`bootstrap/aws/storage.tf`), SNS alerts (`bootstrap/aws/alerts.tf`), GitHub Actions OIDC (`bootstrap/aws/oidc.tf`), and the planned Immich S3 Deep Archive monthly archive ([[504-immich-photo-backup|docs/504]]) remain in place and integrate into the landing zone.

---

## 🏛️ Target Architecture

All OU and account names follow [[105-naming-conventions|docs/105]] (`ou-aws-*`, `acct-aws-*`), using `<root-id>` as the placeholder for the AWS Organizations root suffix (`r-****`).

```mermaid
graph TD
    subgraph Org["AWS Organizations (root: &lt;root-id&gt;)"]
        Mgmt["acct-aws-mgmt-payer-infra-prod-&lt;root-id&gt;<br/>Management Account · Control Tower · IAM Identity Center<br/>(Existing account: S3 backups, tfstate, SNS, GitHub OIDC)"]

        Mgmt --> SecOU["ou-aws-security-prod-&lt;root-id&gt;"]
        Mgmt --> InfraOU["ou-aws-infrastructure-prod-&lt;root-id&gt;"]
        Mgmt --> WorkOU["ou-aws-workloads-prod-&lt;root-id&gt;"]
        Mgmt --> SbxOU["ou-aws-sandbox-lab-&lt;root-id&gt;"]

        SecOU --> LogAcct["acct-aws-security-logarchive-infra-prod-&lt;root-id&gt;<br/>Centralized CloudTrail S3 Log Vault"]
        SecOU --> AuditAcct["acct-aws-security-tooling-infra-prod-&lt;root-id&gt;<br/>Security Audit · Delegated IAM Access Analyzer"]

        InfraOU --> AftAcct["acct-aws-aft-mgmt-infra-prod-&lt;root-id&gt;<br/>AFT Management (aft_enable_vpc = false)"]

        WorkOU --> HomelabAcct["acct-aws-homelab-prod-&lt;root-id&gt;<br/>Always-on Homelab AWS Workloads"]

        SbxOU --> SbxAcct["acct-aws-sandbox-lab-&lt;root-id&gt;<br/>On-Demand SAA/SAP Labs (TGW, NAT, NFW — destroyed after use)"]
    end

    IdP["Microsoft Entra ID"] -->|"SAML + SCIM"| SSO["IAM Identity Center (aws sso login)"]
    SSO -.-> Mgmt & AuditAcct & AftAcct & HomelabAcct & SbxAcct
    GHA["GitHub Actions (OIDC)"] -->|"Scoped Plan/Apply Roles"| HomelabAcct & SbxAcct
    AftAcct -->|"AFT Vending Pipelines"| WorkOU & SbxOU
    Talos["On-Prem Talos K8s Cluster"] -->|"Keyless OIDC / Roles Anywhere (Phase 5)"| Mgmt
```

### Existing Management Account Trade-Off

Today, the single AWS account managed by `bootstrap/aws/` already hosts the Object-Locked S3 backup bucket (`bootstrap/aws/backups.tf`), Terraform remote state (`bootstrap/aws/storage.tf`), SNS alerts (`bootstrap/aws/alerts.tf`), and GitHub Actions OIDC (`bootstrap/aws/oidc.tf`). Enabling AWS Organizations on this account converts it into the **Management Account** (`acct-aws-mgmt-payer-infra-prod-<root-id>`).

- **Enterprise norm:** workloads do not live in the Management Account.
- **Homelab pragmatic call:** keep the existing Object-Locked S3 backup bucket and bootstrap state in the Management Account rather than attempting a complex S3 Object Lock migration across accounts. All *new* AWS workloads, CI/CD targets, and disposable labs are vended strictly into member accounts (`acct-aws-homelab-prod-<root-id>` and `acct-aws-sandbox-lab-<root-id>`).

---

## 💰 How Control Tower + AFT Stay Under $10/Month

Control Tower and Account Factory for Terraform (AFT) carry **$0 software license fees**, yet naive default deployments commonly cost **$60–$140+/month** because of two hidden infrastructure traps. Avoiding both keeps the always-on estate inside the $10/month ceiling.

### Trap 1 — AWS Config Inside Control Tower (~$15–$50/mo if unchecked)

Legacy Control Tower (v3.x) forced continuous **AWS Config** recording across every governed account and region, billing per Configuration Item (CI) and per Config rule evaluation. **AWS Control Tower Landing Zone v4.0** (`aws_controltower_landing_zone` with `version = "4.0"`) makes core integrations modular and explicitly configurable in `manifest_json`:

| Option | Configuration | Monthly Cost | Trade-off |
|---|---|---|---|
| **Recommended baseline** | `version = "4.0"`, `governedRegions = ["us-east-2"]`, `centralizedLogging.enabled = true`, `config.enabled = false` | **~$0.50–$1.50/mo** (S3 log storage only; first org CloudTrail management trail is $0) | **AWS Config cost drops to $0.** Preventive controls (SCPs), Proactive controls, centralized CloudTrail, and OU governance stay active. Disabling `config` in v4.0 also requires disabling CT-managed `securityRoles`, `accessManagement`, and `backup`—so IAM Identity Center permission sets and cross-account security roles are managed directly in Terraform (cleaner for learning). |
| **Config-enabled alternative** | `config.enabled = true`, 1 region (`us-east-2`) | **~$5.00–$15.00/mo** across 4–5 quiet accounts | Unlocks CT Detective controls, but Config CIs and rule evaluations can push past the $10/mo target unless tuned with 24-hour periodic recording and resource-type exclusions. |

### Trap 2 — AFT Default VPC (~$50–$90/mo idle)

The official Terraform AFT module (`aws-ia/terraform-aws-control_tower_account_factory`) defaults to `aft_enable_vpc = true`, which provisions a dedicated VPC in `acct-aws-aft-mgmt-infra-prod-<root-id>` containing **NAT Gateways** (~$32.40/mo each) and **VPC Interface Endpoints** (~$7.20/mo each).

- **Mitigation:** Set **`aft_enable_vpc = false`**. AFT runs serverless/publicly routed without a dedicated VPC, dropping networking charges to **$0.00/month**.
- **Remaining AFT baseline costs (idle):**
  - **KMS Customer Managed Key (CMK):** **$1.00/month** per active CMK (`alias/aft`). Keep optional extra CMK toggles (such as separate CloudWatch Log Group or SNS CMK encryption) disabled unless needed so CMK count stays at 1–2 keys.
  - **AWS CodePipeline:** **$1.00/month per active pipeline** (pipelines with no executions during a billing month are not billed). During idle months after setup, CodePipeline charges drop toward **$0**.
  - **CodeBuild / Step Functions / Lambda / DynamoDB / EventBridge / S3:** serverless pay-per-execution—pennies per month when idle, and well under $1–$2 during occasional account vending runs.

> [!WARNING] Pre-Phase-3 Verification Checkpoint (AFT + Control Tower 4.0)
> Before applying Phase 3, verify compatibility of the target `aws-ia/terraform-aws-control_tower_account_factory` release (`account_vending_method = "organizations"` vs. `"service_catalog"`) against a Control Tower **v4.0** landing zone with `config.enabled = false` and `securityRoles.enabled = false`.
>
> **If AFT hard-requires Control Tower `config` or `securityRoles`:** choose one of three documented fallbacks rather than silently absorbing a $20+ bill:
> 1. **On-demand AFT lab:** deploy AFT in a dedicated lab session to practice the full workflow, then tear down AFT/Config afterward.
> 2. **Config with 1 region + strict filtering:** enable CT Config in `us-east-2` only, override member recorders to 24-hour periodic recording with exclusions, and verify daily Cost Explorer spend stays under $10/mo.
> 3. **Lightweight GitHub Actions OIDC account vending:** provision `aws_organizations_account` via Terraform + GitHub Actions OIDC and enroll into Control Tower OUs automatically (~$0/mo).

### Monthly Cost Budget (Always-On Home-Prod Baseline)

| Layer | Scope | Estimated Monthly Cost |
|---|---|---|
| **Existing AWS footprint** | Object-Locked S3 backups, Terraform state S3, SNS alerts, GitHub OIDC | ~$0.50–$2.00 |
| **Phase 0 — Cost Guardrails** | AWS Budgets (actual + forecasted) + Cost Anomaly Detection | $0.00 |
| **Phase 1 — Org + Identity** | AWS Organizations, OUs, SCPs, IAM Identity Center (`aws sso login`) | $0.00 |
| **Phase 2 — Control Tower v4.0** | `us-east-2` only, `centralizedLogging` on, `config` off | ~$0.50–$1.50 |
| **Phase 3 — AFT (`aft_enable_vpc = false`)** | `aft-mgmt` account, 1 primary KMS CMK, serverless pipelines (idle) | ~$1.00–$3.00 *(~$3–$6 in active vending months)* |
| **Total Always-On Baseline** | **Full home-prod landing zone + AFT** | **~$2.00–$6.50/month** *(Target: < $10/mo)* |

### Hard "Never Leave Running" Cost Traps

| Resource / Service | Idle Monthly Cost | Policy |
|---|---|---|
| **NAT Gateway** | ~$32.40/mo per GW + data | **On-demand sandbox only** (`acct-aws-sandbox-lab-<root-id>`), destroy same day |
| **AWS Transit Gateway** | ~$36.00/mo per VPC attachment | **On-demand sandbox only**, destroy same day |
| **VPC Interface Endpoints (PrivateLink)** | ~$7.20/mo per endpoint per AZ | **On-demand sandbox only**, destroy same day |
| **AWS Network Firewall** | ~$285.00/mo per endpoint | **On-demand sandbox only**, destroy same day |
| **AWS Config / GuardDuty / Security Hub (multi-region)** | ~$10–$60+/mo | Keep off in always-on baseline or strictly capped; test in timeboxed trials |
| **Unused KMS CMKs** | $1.00/mo per key | Use SSE-S3 / AWS-managed keys where CMKs aren't required |

---

## 📅 Phased Roadmap

Each phase is a single checkpoint: review the Terraform `plan`, confirm cost impact, apply, and verify before starting the next phase.

| Phase | Scope | Monthly Cost | Status |
|---|---|---|---|
| **0** | **Cost Guardrails & Bootstrap Hygiene:** AWS Budgets ($5 / $10 / $15 actual + forecasted) + Cost Anomaly Detection ([[421-aws-lab-cost-guardrails|docs/421]]); review `bootstrap/aws/` local state and retire leftover unused CDK bootstrap/OIDC resources ([[413-bedrock-ai-gateway-decommission|docs/413]]) | $0.00 | 🔨 Step 0A ready to apply |
| **1** | **Organizations, OUs, SCPs & IAM Identity Center:** Enable `aws_organizations_organization` (`feature_set = "ALL"`), build [[105-naming-conventions|docs/105]] OU tree, attach baseline SCPs (region lock to `us-east-2` + `us-east-1` global, deny member root login, deny leaving org / disabling CloudTrail, block expensive non-lab services in prod OUs), and stand up IAM Identity Center federated directly to Microsoft Entra ID via SAML 2.0 + SCIM (`aws sso login`, replacing fragile passkey/browser `aws login`) | $0.00 | ⏳ |
| **2** | **Control Tower Landing Zone v4.0:** Deploy `aws_controltower_landing_zone` (`version = "4.0"`) in `us-east-2` with Log Archive + Security Audit accounts, `centralizedLogging.enabled = true`, `config.enabled = false`, and baseline preventative/proactive controls. Observe real daily billing for 1 week before Phase 3 | ~$0.50–$1.50 | ⏳ |
| **3** | **Account Factory for Terraform (AFT):** Gate on CT 4.0 compatibility check; provision `acct-aws-aft-mgmt-infra-prod-<root-id>` with `aft_enable_vpc = false`, GitHub CodeConnections integration, and AFT request/customization repositories | ~$1.00–$3.00 *(idle)* | ⏳ |
| **4** | **Workload & CI/CD Account Vending:** Vend `acct-aws-homelab-prod-<root-id>` and `acct-aws-sandbox-lab-<root-id>` via AFT; configure scoped GitHub Actions OIDC plan/apply roles in `infra-cloud-deployments`; enable delegated free-tier IAM Access Analyzer (external access) in Audit account | ~$0.00 | ⏳ |
| **5** | **Homelab Keyless Integration:** Replace the static IAM user access key for Talos S3 backups (`bootstrap/aws/backups.tf`) with keyless federation (IAM Roles Anywhere or OIDC federation); onboard monthly Immich S3 Deep Archive ([[504-immich-photo-backup|docs/504]]) | Pennies + storage | ⏳ |
| **6** | **On-Demand `SAA-C03` / `SAP-C02` Labs:** Separate disposable Terraform roots targeting `acct-aws-sandbox-lab-<root-id>` with automated teardown (Transit Gateway hub-and-spoke, centralized egress, PrivateLink, Route 53 Resolver, multi-region DR drills) | Pay per hour *($0 idle)* | ⏳ |

---

## 📂 Repository & Code Ownership Boundaries

| Directory / Repo | Applied By | Owns |
|---|---|---|
| `personal-technology/bootstrap/aws/` | Human operator (local) | Management account guardrails: AWS Budgets, Cost Anomaly Detection, S3 backups, Terraform state bucket, SNS alerts, GitHub OIDC providers |
| `personal-technology/bootstrap/aws_organization/` | Human operator (local) | AWS Organizations, OUs, SCPs, IAM Identity Center permission sets/assignments, Control Tower Landing Zone v4.0 |
| `personal-technology/bootstrap/aws_aft/` | Human operator (bootstrap) → AFT pipelines | AFT management account wiring, `aws-ia/control_tower_account_factory` module (`aft_enable_vpc = false`), AFT GitHub repo connections |
| `infra-cloud-deployments` (`terraform/aws/`) | GitHub Actions OIDC | Member-account workloads (`acct-aws-homelab-prod-<root-id>`) and disposable lab roots (`acct-aws-sandbox-lab-<root-id>`); never manages org governance or its own IAM permissions |

---

## 🔗 Related

- [[421-aws-lab-cost-guardrails|421 - AWS Lab Cost Guardrails (Phase 0)]]
- [[105-naming-conventions|105 - Global Resource Naming Conventions]]
- [[404-aws-landing-zone-organizations-terraform|404 - AWS Multi-Account Landing Zone (Early Draft, Superseded)]]
- [[405-aws-account-factory-terraform|405 - Automated AWS Account Provisioning (Early Draft, Superseded)]]
- [[409-github-cloud-oidc-gitops|409 - GitHub Actions Multi-Cloud OIDC]]
- [[411-azure-mini-enterprise-architecture|411 - Azure Mini Enterprise Architecture (Parked)]]
- [[412-azure-lab-cost-guardrails|412 - Azure Lab Cost Guardrails]]
- [[413-bedrock-ai-gateway-decommission|413 - Bedrock AI Gateway Decommission]]
- [[414-aws-access-hygiene|414 - AWS Access Hygiene]]
- [[504-immich-photo-backup|504 - Immich Offsite Photo Backup]]
