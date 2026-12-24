# ==============================================================================
# AWS Management Account & Organization Bootstrap (Phase 0)
# ==============================================================================
# Applied locally by the human operator using AWS_PROFILE=mgmt-admin.
#
# Phase 0 (active): Org-wide Budgets + Cost Anomaly Detection (budgets.tf).
# Phase 1+ (parked until SAP-C02): OUs, baseline SCPs, Terraform-managed IAM
# Identity Center permission sets, and Control Tower Landing Zone v4.0.
# ==============================================================================

data "aws_caller_identity" "current" {}

data "aws_organizations_organization" "current" {}
