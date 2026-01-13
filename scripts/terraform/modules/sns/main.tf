terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

resource "aws_sns_topic" "this" {
  name              = var.topic_name
  display_name      = var.display_name
  fifo_topic        = var.fifo_topic
  content_based_deduplication = var.content_based_deduplication

  # Delivery policy
  delivery_policy = var.delivery_policy

  # KMS encryption
  kms_master_key_id = var.kms_master_key_id

  # HTTP settings
  http_success_feedback_role_arn    = var.http_success_feedback_role_arn
  http_success_feedback_sample_rate = var.http_success_feedback_sample_rate
  http_failure_feedback_role_arn    = var.http_failure_feedback_role_arn

  # Lambda settings
  lambda_success_feedback_role_arn    = var.lambda_success_feedback_role_arn
  lambda_success_feedback_sample_rate = var.lambda_success_feedback_sample_rate
  lambda_failure_feedback_role_arn    = var.lambda_failure_feedback_role_arn

  # SQS settings
  sqs_success_feedback_role_arn    = var.sqs_success_feedback_role_arn
  sqs_success_feedback_sample_rate = var.sqs_success_feedback_sample_rate
  sqs_failure_feedback_role_arn    = var.sqs_failure_feedback_role_arn

  # Firehose settings
  firehose_success_feedback_role_arn    = var.firehose_success_feedback_role_arn
  firehose_success_feedback_sample_rate = var.firehose_success_feedback_sample_rate
  firehose_failure_feedback_role_arn    = var.firehose_failure_feedback_role_arn

  # Application settings
  application_success_feedback_role_arn    = var.application_success_feedback_role_arn
  application_success_feedback_sample_rate = var.application_success_feedback_sample_rate
  application_failure_feedback_role_arn    = var.application_failure_feedback_role_arn

  # Signature version
  signature_version = var.signature_version

  # Tracing configuration
  tracing_config = var.tracing_config

  tags = merge(
    var.tags,
    {
      Name = var.topic_name
    }
  )
}

# SNS Topic Policy
resource "aws_sns_topic_policy" "this" {
  count = var.topic_policy != null ? 1 : 0

  arn    = aws_sns_topic.this.arn
  policy = var.topic_policy
}

# SNS Topic Subscriptions
resource "aws_sns_topic_subscription" "this" {
  for_each = { for idx, sub in var.subscriptions : idx => sub }

  topic_arn = aws_sns_topic.this.arn
  protocol  = each.value.protocol
  endpoint  = each.value.endpoint

  endpoint_auto_confirms = lookup(each.value, "endpoint_auto_confirms", false)
  confirmation_timeout_in_minutes = lookup(each.value, "confirmation_timeout_in_minutes", 1)
  raw_message_delivery = lookup(each.value, "raw_message_delivery", false)

  filter_policy        = lookup(each.value, "filter_policy", null)
  filter_policy_scope  = lookup(each.value, "filter_policy_scope", null)
  redrive_policy       = lookup(each.value, "redrive_policy", null)
  delivery_policy      = lookup(each.value, "delivery_policy", null)

  subscription_role_arn = lookup(each.value, "subscription_role_arn", null)
  replay_policy        = lookup(each.value, "replay_policy", null)
}

# Data source for current AWS account
data "aws_caller_identity" "current" {}

# Data source for current AWS region
data "aws_region" "current" {}
