variable "topic_name" {
  description = "Name of the SNS topic"
  type        = string
}

variable "display_name" {
  description = "Display name for the topic"
  type        = string
  default     = null
}

variable "fifo_topic" {
  description = "Boolean indicating whether or not to create a FIFO topic"
  type        = bool
  default     = false
}

variable "content_based_deduplication" {
  description = "Enable content-based deduplication for FIFO topics"
  type        = bool
  default     = false
}

variable "delivery_policy" {
  description = "SNS delivery policy JSON"
  type        = string
  default     = null
}

variable "kms_master_key_id" {
  description = "ID of an AWS KMS key for server-side encryption"
  type        = string
  default     = null
}

# HTTP feedback
variable "http_success_feedback_role_arn" {
  description = "IAM role for successful HTTP deliveries"
  type        = string
  default     = null
}

variable "http_success_feedback_sample_rate" {
  description = "Sample rate for successful HTTP deliveries"
  type        = number
  default     = null
}

variable "http_failure_feedback_role_arn" {
  description = "IAM role for failed HTTP deliveries"
  type        = string
  default     = null
}

# Lambda feedback
variable "lambda_success_feedback_role_arn" {
  description = "IAM role for successful Lambda deliveries"
  type        = string
  default     = null
}

variable "lambda_success_feedback_sample_rate" {
  description = "Sample rate for successful Lambda deliveries"
  type        = number
  default     = null
}

variable "lambda_failure_feedback_role_arn" {
  description = "IAM role for failed Lambda deliveries"
  type        = string
  default     = null
}

# SQS feedback
variable "sqs_success_feedback_role_arn" {
  description = "IAM role for successful SQS deliveries"
  type        = string
  default     = null
}

variable "sqs_success_feedback_sample_rate" {
  description = "Sample rate for successful SQS deliveries"
  type        = number
  default     = null
}

variable "sqs_failure_feedback_role_arn" {
  description = "IAM role for failed SQS deliveries"
  type        = string
  default     = null
}

# Firehose feedback
variable "firehose_success_feedback_role_arn" {
  description = "IAM role for successful Firehose deliveries"
  type        = string
  default     = null
}

variable "firehose_success_feedback_sample_rate" {
  description = "Sample rate for successful Firehose deliveries"
  type        = number
  default     = null
}

variable "firehose_failure_feedback_role_arn" {
  description = "IAM role for failed Firehose deliveries"
  type        = string
  default     = null
}

# Application feedback
variable "application_success_feedback_role_arn" {
  description = "IAM role for successful application deliveries"
  type        = string
  default     = null
}

variable "application_success_feedback_sample_rate" {
  description = "Sample rate for successful application deliveries"
  type        = number
  default     = null
}

variable "application_failure_feedback_role_arn" {
  description = "IAM role for failed application deliveries"
  type        = string
  default     = null
}

variable "signature_version" {
  description = "Signature version for SNS messages (1 or 2)"
  type        = string
  default     = null
}

variable "tracing_config" {
  description = "Tracing mode for the topic (PassThrough or Active)"
  type        = string
  default     = null
}

variable "topic_policy" {
  description = "JSON policy for the SNS topic"
  type        = string
  default     = null
}

variable "subscriptions" {
  description = "List of SNS topic subscriptions"
  type = list(object({
    protocol                        = string
    endpoint                        = string
    endpoint_auto_confirms          = optional(bool, false)
    confirmation_timeout_in_minutes = optional(number, 1)
    raw_message_delivery            = optional(bool, false)
    filter_policy                   = optional(string)
    filter_policy_scope             = optional(string)
    redrive_policy                  = optional(string)
    delivery_policy                 = optional(string)
    subscription_role_arn           = optional(string)
    replay_policy                   = optional(string)
  }))
  default = []
}

variable "tags" {
  description = "Tags to apply to resources"
  type        = map(string)
  default     = {}
}
