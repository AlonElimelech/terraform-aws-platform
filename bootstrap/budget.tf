# Day 1 budget alarms. Move this file to the folder you choose in Step 3, then fill the TODOs.
# Cost: $0. A budget that only sends alerts is free.

variable "alert_email" {
  description = "Address that receives the budget alerts. Set it in terraform.tfvars, which is gitignored."
  type        = string

  validation {
    condition     = strcontains(var.alert_email, "@")
    error_message = "alert_email must contain an '@' character."
  }

}

resource "aws_budgets_budget" "monthly" {
  name         = "monthly-total"
  budget_type  = "COST"
  time_unit    = "MONTHLY"
  limit_amount = "40"
  limit_unit   = "USD"

  notification {
    comparison_operator        = "GREATER_THAN"
    notification_type          = "FORECASTED"
    threshold                  = 50
    threshold_type             = "PERCENTAGE"
    subscriber_email_addresses = [var.alert_email]
  }

  notification {
    comparison_operator        = "GREATER_THAN"
    notification_type          = "ACTUAL"
    threshold                  = 40
    threshold_type             = "ABSOLUTE_VALUE"
    subscriber_email_addresses = [var.alert_email]
  }
}
