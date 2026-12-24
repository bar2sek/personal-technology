output "management_account_id" {
  description = "AWS Management Account ID"
  value       = data.aws_caller_identity.current.account_id
}

output "organization_id" {
  description = "AWS Organization ID"
  value       = data.aws_organizations_organization.current.id
}

output "organization_root_id" {
  description = "AWS Organization Root ID"
  value       = data.aws_organizations_organization.current.roots[0].id
}

output "monthly_budget_name" {
  description = "Name of the org-wide AWS Budgets monthly cost guardrail"
  value       = aws_budgets_budget.monthly_cost.name
}

output "cost_anomaly_monitor_arn" {
  description = "ARN of the Cost Explorer dimensional service anomaly monitor"
  value       = aws_ce_anomaly_monitor.services.arn
}
