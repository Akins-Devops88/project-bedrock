resource "aws_budgets_budget" "bedrock" {
  count = var.use_emulator ? 0 : 1

  name         = "bedrock-budget"
  budget_type  = "COST"
  limit_amount = "20"
  limit_unit   = "USD"
  time_unit    = "MONTHLY"

  time_period_start = "2026-12-01_00:00"

  cost_filter {
    name = "TagKeyValue"
    values = [
      "user:Project$barakat-2026-capstone"
    ]
  }

  notification {
    comparison_operator        = "GREATER_THAN"
    threshold                  = 80
    threshold_type             = "PERCENTAGE"
    notification_type          = "ACTUAL"
    subscriber_email_addresses = ["acaciatechng@gmail.com"]
  }

  tags = {
    Project = var.project_tag
  }
}
