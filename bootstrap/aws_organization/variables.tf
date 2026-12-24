variable "aws_region" {
  type        = string
  description = "Primary AWS deployment region"
  default     = "us-east-2"
}

variable "platform" {
  type        = string
  description = "Abbreviated cloud platform name"
  default     = "aws"
}

variable "product" {
  type        = string
  description = "General product or workload name"
  default     = "homelab"
}

variable "env" {
  type        = string
  description = "Deployment environment (prod or nonprod)"
  default     = "prod"
}

variable "iteration" {
  type        = string
  description = "Resource iteration sequence"
  default     = "001"
}

variable "alert_email" {
  type        = string
  description = "Email address for org-wide budget and cost anomaly alerts. Set in gitignored terraform.tfvars."
  sensitive   = true
}

variable "monthly_budget_usd" {
  type        = number
  description = "Monthly org-wide AWS cost budget ceiling in USD (within the 2 free budgets per account)."
  default     = 10
}

variable "anomaly_threshold_usd" {
  type        = number
  description = "Minimum daily dollar impact (USD) required to trigger a Cost Anomaly Detection email alert."
  default     = 2
}
