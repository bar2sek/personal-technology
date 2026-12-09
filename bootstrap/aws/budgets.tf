# ==============================================================================
# Cost Guardrails: AWS Budgets + Cost Anomaly Detection (Phase 0)
# ==============================================================================
# IMPORTANT: AWS Budgets and Cost Anomaly Detection NOTIFY only—they never stop,
# throttle, or delete resources. Hard backstops come from SCPs (Phase 1) and
# keeping hourly-billed lab infrastructure in disposable sandbox roots (Phase 6).
#
# Cost & Free-Tier Design:
#   - AWS grants 2 free budgets per account/month ($0.02/day per additional budget).
#     One multi-threshold budget (50% / 80% / 100% / 150% actual + 100% forecasted)
#     covers all warning tiers at $0.00/month.
#   - include_credit = false ensures promotional credits never mask real burn.
#   - Cost Anomaly Detection (1 DIMENSIONAL monitor + DAILY email subscription) is
#     free and catches forgotten hourly resources within ~24 hours.
# ==============================================================================

locals {
  # On a $10 monthly ceiling, triggers email alerts at $5, $8, $10, and $15 actual spend.
  budget_actual_thresholds = [50, 80, 100, 150]
}

resource "aws_budgets_budget" "monthly_cost" {
  name         = "budget-${var.platform}-homelab-${var.env}-${var.iteration}"
  budget_type  = "COST"
  limit_amount = tostring(var.monthly_budget_usd)
  limit_unit   = "USD"
  time_unit    = "MONTHLY"

  cost_types {
    include_credit             = false
    include_discount           = true
    include_other_subscription = true
    include_recurring          = true
    include_refund             = false
    include_subscription       = true
    include_support            = true
    include_tax                = true
    include_upfront            = true
    use_amortized              = false
    use_blended                = false
  }

  dynamic "notification" {
    for_each = local.budget_actual_thresholds
    content {
      comparison_operator        = "GREATER_THAN"
      threshold                  = notification.value
      threshold_type             = "PERCENTAGE"
      notification_type          = "ACTUAL"
      subscriber_email_addresses = [var.alert_email]
    }
  }

  notification {
    comparison_operator        = "GREATER_THAN"
    threshold                  = 100
    threshold_type             = "PERCENTAGE"
    notification_type          = "FORECASTED"
    subscriber_email_addresses = [var.alert_email]
  }
}

resource "aws_ce_anomaly_monitor" "services" {
  name              = "ce-${var.platform}-services-${var.env}-${var.iteration}"
  monitor_type      = "DIMENSIONAL"
  monitor_dimension = "SERVICE"
}

resource "aws_ce_anomaly_subscription" "daily_email" {
  name             = "ce-${var.platform}-anomaly-daily-${var.env}-${var.iteration}"
  frequency        = "DAILY"
  monitor_arn_list = [aws_ce_anomaly_monitor.services.arn]

  subscriber {
    type    = "EMAIL"
    address = var.alert_email
  }

  threshold_expression {
    dimension {
      key           = "ANOMALY_TOTAL_IMPACT_ABSOLUTE"
      match_options = ["GREATER_THAN_OR_EQUAL"]
      values        = [tostring(var.anomaly_threshold_usd)]
    }
  }
}
