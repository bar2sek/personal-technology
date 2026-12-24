---
title: "AWS Lab Cost Guardrails: Budgets & Cost Anomaly Detection (Phase 0)"
date: 2026-12-08
tags:
  - aws
  - finops
  - aws/budgets
  - aws/cost-anomaly
  - terraform
  - runbook
status: evergreen
aliases:
  - "AWS Cost Guardrails"
  - "AWS Phase 0"
---

# 💰 AWS Lab Cost Guardrails: Budgets & Cost Anomaly Detection (Phase 0)

Phase 0 (Step 0A) of the [[420-aws-mini-enterprise-architecture|AWS Mini Enterprise]]. It deploys **$0.00/month** alerting guardrails before any AWS Organizations, Control Tower, or Account Factory resources are created.

Code: `bootstrap/aws_organization/budgets.tf`, `bootstrap/aws_organization/variables.tf`, `bootstrap/aws_organization/outputs.tf` (applied locally against the clean Management Account via `AWS_PROFILE=mgmt-admin just tf-plan aws_organization` / `just tf-apply aws_organization`).

---

## 🧠 How AWS Cost Controls Work

> [!WARNING] Budgets and anomaly alerts never stop spending
> AWS Budgets and Cost Anomaly Detection are **notification systems**, not spending caps. When an alarm fires, nothing is stopped, throttled, or deleted automatically. Hard spend prevention comes from Service Control Policies (Phase 1) and isolating hourly-billed services inside disposable sandbox roots (Phase 6).

| Control | What It Does | Latency | Monthly Cost |
|---|---|---|---|
| **Budget, Actual thresholds** | Emails when month-to-date uncredited spend crosses 50% (\$5), 80% (\$8), 100% (\$10), and 150% (\$15) | Several hours (billing pipeline lag) | \$0.00 *(1 budget, within 2 free/account)* |
| **Budget, Forecasted threshold** | Emails when projected month-end spend exceeds 100% (\$10), before the money is spent | Same lag, earlier warning | Included in the budget above |
| **Cost Anomaly Detection** | Daily ML evaluation per AWS service; emails when a single-day impact reaches ≥ \$2 | ~24 hours (`DAILY` summary) | \$0.00 |
| **SCP guardrails** (Phase 1) | Blocks disallowed regions and expensive non-lab services at API time | Immediate | \$0.00 |
| **On-demand sandbox teardown** (Phase 6) | Destroys hourly networking (NAT GW, TGW, Network Firewall) after lab sessions | Same day | \$0.00 |

---

## ⚙️ Why These Knobs Were Chosen

| Setting | Value | Rationale |
|---|---|---|
| `monthly_budget_usd` | `10` | Matches the \$10/month baseline target in [[420-aws-mini-enterprise-architecture\|docs/420]]. One budget with 4 actual thresholds stays well inside AWS's 2-budget free allowance (\$0.02/day per budget beyond 2). |
| `include_credit` / `include_refund` | `false` | Prevents AWS promotional credits from masking actual resource consumption (matching the principle in [[413-bedrock-ai-gateway-decommission\|docs/413]]). |
| `time_period_start` | Omitted | Lets AWS default to the first day of the current month without causing plan drift in subsequent months. |
| `monitor_dimension` | `SERVICE` | Groups daily spend by AWS service (`AWS Config`, `EC2 - Other`, `KMS`, etc.) so any unexpected service shows up immediately in the alert email. |
| `anomaly_threshold_usd` | `2` | Catches forgotten hourly resources (such as a NAT Gateway at ~\$1.08/day or Transit Gateway attachment at ~\$1.20/day) within ~1–2 days without noisy penny alerts. |

---

## 🚀 Apply & Verify Runbook

Sign in via Entra ID (`aws sso login`), then plan and apply against the clean Management Account (`mgmt-admin`):

```bash
AWS_PROFILE=mgmt-admin just tf-plan aws_organization
AWS_PROFILE=mgmt-admin just tf-apply aws_organization
```

| Command | Expected Result |
|---|---|
| `AWS_PROFILE=mgmt-admin just tf-plan aws_organization` | `3 to add, 0 to change, 0 to destroy` (`aws_budgets_budget.monthly_cost`, `aws_ce_anomaly_monitor.services`, `aws_ce_anomaly_subscription.daily_email`) |
| `AWS_PROFILE=mgmt-admin just tf-apply aws_organization` | Applies cleanly and outputs `monthly_budget_name` and `cost_anomaly_monitor_arn` |

Read-only CLI verification after applying:

```bash
aws budgets describe-budgets --account-id "$(aws sts get-caller-identity --profile mgmt-readonly --query Account --output text)" --profile mgmt-readonly
aws ce get-anomaly-monitors --profile mgmt-readonly
aws ce get-anomaly-subscriptions --profile mgmt-readonly
```

Expect one `COST` budget (`budget-aws-homelab-prod-001`, limit `10` USD), one `DIMENSIONAL` (`SERVICE`) monitor, and one `DAILY` email subscription.

> [!NOTE] Completed 2026-12-24
> Deployed on the new clean Management Account (`acct-aws-management-infra-prod-8v8j`, Org Root `r-8v8j`) with Entra ID SAML + SCIM (`aws sso login`) live across both accounts. Imported AWS's auto-created `Default-Services-Monitor` into `aws_ce_anomaly_monitor.services` and retired the leftover `CDKToolkit` stack and Bedrock gateway OIDC roles from `bootstrap/aws/`.

---

## ⚠️ Troubleshooting Gotchas

- **Existing default `AWS Services` anomaly monitor:** AWS allows **only one** `DIMENSIONAL` (`SERVICE`) anomaly monitor per account. If AWS already created a default monitor in the account, `aws_ce_anomaly_monitor.services` will fail on apply with a limit error. Inspect existing monitors and import the existing ARN into state instead of creating a second one:

  ```bash
  aws ce get-anomaly-monitors
  just tf aws import aws_ce_anomaly_monitor.services <existing-monitor-arn>
  ```

- **Expired CLI session in `just tf-plan aws`:** `Justfile` uses `AWS_PROFILE=terraform` (`aws configure export-credentials`). Run `aws login --remote` if Terraform reports expired or missing credentials.

---

## ➡️ Next Step (Step 0B)

Before moving to Phase 1 (AWS Organizations + OUs + SCPs + IAM Identity Center):

1. Finish Stage 5 of [[413-bedrock-ai-gateway-decommission|docs/413]] (`bootstrap/aws/` cleanup of leftover `CDKToolkit` stack and gateway OIDC roles) so the Management Account baseline is spotless.
2. Verify `just tf-plan aws` reports `No changes`.

---

## 🔗 Related

- [[420-aws-mini-enterprise-architecture|420 - AWS Mini Enterprise Architecture]]
- [[412-azure-lab-cost-guardrails|412 - Azure Lab Cost Guardrails (Phase 0)]]
- [[413-bedrock-ai-gateway-decommission|413 - Bedrock AI Gateway Decommission]]
- [[414-aws-access-hygiene|414 - AWS Access Hygiene]]
