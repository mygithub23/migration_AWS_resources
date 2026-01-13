variable "queue_name" {
  description = "Name of the SQS queue"
  type        = string
}

variable "delay_seconds" {
  description = "Time in seconds that the delivery of all messages in the queue will be delayed"
  type        = number
  default     = 0
}

variable "max_message_size" {
  description = "Maximum message size in bytes"
  type        = number
  default     = 262144
}

variable "message_retention_seconds" {
  description = "Number of seconds messages are retained"
  type        = number
  default     = 345600
}

variable "receive_wait_time_seconds" {
  description = "Time for which a ReceiveMessage call will wait for a message to arrive"
  type        = number
  default     = 0
}

variable "visibility_timeout_seconds" {
  description = "Visibility timeout for the queue"
  type        = number
  default     = 30
}

variable "fifo_queue" {
  description = "Boolean designating a FIFO queue"
  type        = bool
  default     = false
}

variable "content_based_deduplication" {
  description = "Enable content-based deduplication for FIFO queues"
  type        = bool
  default     = false
}

variable "deduplication_scope" {
  description = "Specifies whether message deduplication occurs at the message group or queue level (messageGroup or queue)"
  type        = string
  default     = null
}

variable "fifo_throughput_limit" {
  description = "Specifies whether the FIFO queue throughput quota applies to the entire queue or per message group (perQueue or perMessageGroupId)"
  type        = string
  default     = null
}

variable "redrive_policy" {
  description = "Redrive policy for the queue (JSON)"
  type = object({
    deadLetterTargetArn = string
    maxReceiveCount     = number
  })
  default = null
}

variable "redrive_allow_policy" {
  description = "Redrive allow policy for the queue"
  type = object({
    redrivePermission = string
    sourceQueueArns   = optional(list(string))
  })
  default = null
}

variable "sqs_managed_sse_enabled" {
  description = "Enable SQS managed server-side encryption"
  type        = bool
  default     = true
}

variable "kms_master_key_id" {
  description = "ID of an AWS KMS key for server-side encryption"
  type        = string
  default     = null
}

variable "kms_data_key_reuse_period_seconds" {
  description = "Length of time in seconds for which Amazon SQS can reuse a data key"
  type        = number
  default     = 300
}

variable "policy" {
  description = "JSON policy for the SQS queue"
  type        = string
  default     = null
}

variable "queue_policy" {
  description = "JSON policy for the SQS queue (alternative to policy)"
  type        = string
  default     = null
}

variable "create_dlq" {
  description = "Whether to create a dead letter queue"
  type        = bool
  default     = false
}

variable "dlq_message_retention_seconds" {
  description = "Message retention for DLQ in seconds"
  type        = number
  default     = 1209600
}

variable "dlq_redrive_allow_policy" {
  description = "Redrive allow policy for the DLQ"
  type = object({
    redrivePermission = string
    sourceQueueArns   = optional(list(string))
  })
  default = null
}

variable "tags" {
  description = "Tags to apply to resources"
  type        = map(string)
  default     = {}
}
