terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

resource "aws_sqs_queue" "this" {
  name                       = var.queue_name
  delay_seconds              = var.delay_seconds
  max_message_size           = var.max_message_size
  message_retention_seconds  = var.message_retention_seconds
  receive_wait_time_seconds  = var.receive_wait_time_seconds
  visibility_timeout_seconds = var.visibility_timeout_seconds

  # FIFO queue specific settings
  fifo_queue                  = var.fifo_queue
  content_based_deduplication = var.content_based_deduplication
  deduplication_scope         = var.deduplication_scope
  fifo_throughput_limit       = var.fifo_throughput_limit

  # Dead letter queue
  redrive_policy = var.redrive_policy != null ? jsonencode(var.redrive_policy) : null

  # Allow policy for DLQ
  redrive_allow_policy = var.redrive_allow_policy != null ? jsonencode(var.redrive_allow_policy) : null

  # Server-side encryption
  sqs_managed_sse_enabled = var.sqs_managed_sse_enabled
  kms_master_key_id       = var.kms_master_key_id
  kms_data_key_reuse_period_seconds = var.kms_data_key_reuse_period_seconds

  # Policy
  policy = var.policy

  tags = merge(
    var.tags,
    {
      Name = var.queue_name
    }
  )
}

# Dead Letter Queue (if needed)
resource "aws_sqs_queue" "dlq" {
  count = var.create_dlq ? 1 : 0

  name                       = "${var.queue_name}-dlq"
  delay_seconds              = 0
  max_message_size           = var.max_message_size
  message_retention_seconds  = var.dlq_message_retention_seconds
  receive_wait_time_seconds  = var.receive_wait_time_seconds
  visibility_timeout_seconds = var.visibility_timeout_seconds

  fifo_queue                  = var.fifo_queue
  content_based_deduplication = var.content_based_deduplication

  sqs_managed_sse_enabled = var.sqs_managed_sse_enabled
  kms_master_key_id       = var.kms_master_key_id
  kms_data_key_reuse_period_seconds = var.kms_data_key_reuse_period_seconds

  tags = merge(
    var.tags,
    {
      Name = "${var.queue_name}-dlq"
      Type = "DeadLetterQueue"
    }
  )
}

# Queue Policy
resource "aws_sqs_queue_policy" "this" {
  count = var.queue_policy != null ? 1 : 0

  queue_url = aws_sqs_queue.this.id
  policy    = var.queue_policy
}

# Redrive allow policy for DLQ
resource "aws_sqs_queue_redrive_allow_policy" "this" {
  count = var.create_dlq && var.dlq_redrive_allow_policy != null ? 1 : 0

  queue_url = aws_sqs_queue.dlq[0].id
  redrive_allow_policy = jsonencode(var.dlq_redrive_allow_policy)
}
