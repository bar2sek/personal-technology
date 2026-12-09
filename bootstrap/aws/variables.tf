variable "aws_region" {
  description = "Target AWS Region"
  type        = string
  default     = "us-east-2"
}

variable "region_code" {
  description = "Shortened AWS Region Code (use2 for us-east-2)"
  type        = string
  default     = "use2"
}

variable "platform" {
  description = "Platform identifier"
  type        = string
  default     = "aws"
}

variable "env" {
  description = "Deployment environment"
  type        = string
  default     = "prod"
}

variable "iteration" {
  description = "Resource iteration sequence"
  type        = string
  default     = "001"
}

variable "github_repo_name" {
  description = "Target GitHub repository for OIDC federation (owner/repo)"
  type        = string
  default     = "bar2sek/infra-cloud-deployments"
}

variable "alert_email" {
  description = "Email address subscribed to the shared alerts SNS topic. Set in the gitignored terraform.tfvars."
  type        = string
  sensitive   = true # personal data: keep it out of plan output and logs
}

variable "monthly_budget_usd" {
  description = "Monthly AWS cost budget ceiling in USD (alerting baseline; stays within the 2 free budgets per account)."
  type        = number
  default     = 10
}

variable "anomaly_threshold_usd" {
  description = "Minimum daily dollar impact (USD) required to trigger a Cost Anomaly Detection email alert."
  type        = number
  default     = 2
}
