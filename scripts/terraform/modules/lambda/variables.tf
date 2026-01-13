variable "function_name" {
  description = "Name of the Lambda function"
  type        = string
}

variable "code_path" {
  description = "Path to the Lambda function deployment package"
  type        = string
}

variable "handler" {
  description = "Lambda function handler"
  type        = string
}

variable "runtime" {
  description = "Lambda function runtime"
  type        = string
}

variable "role_arn" {
  description = "ARN of the IAM role for Lambda execution"
  type        = string
}

variable "timeout" {
  description = "Function timeout in seconds"
  type        = number
  default     = 3
}

variable "memory_size" {
  description = "Amount of memory in MB"
  type        = number
  default     = 128
}

variable "description" {
  description = "Description of the Lambda function"
  type        = string
  default     = ""
}

variable "environment_variables" {
  description = "Environment variables for the Lambda function"
  type        = map(string)
  default     = {}
}

variable "vpc_config" {
  description = "VPC configuration for the Lambda function"
  type = object({
    subnet_ids         = list(string)
    security_group_ids = list(string)
  })
  default = null
}

variable "dead_letter_config" {
  description = "Dead letter queue configuration"
  type = object({
    target_arn = string
  })
  default = null
}

variable "tracing_mode" {
  description = "X-Ray tracing mode (Active or PassThrough)"
  type        = string
  default     = null
}

variable "layers" {
  description = "List of Lambda layer ARNs"
  type        = list(string)
  default     = []
}

variable "reserved_concurrent_executions" {
  description = "Reserved concurrent executions for the function"
  type        = number
  default     = -1
}

variable "ephemeral_storage_size" {
  description = "Size of ephemeral storage in MB"
  type        = number
  default     = null
}

variable "architectures" {
  description = "Instruction set architecture (x86_64 or arm64)"
  type        = list(string)
  default     = ["x86_64"]
}

variable "file_system_config" {
  description = "EFS file system configuration"
  type = object({
    arn              = string
    local_mount_path = string
  })
  default = null
}

variable "image_config" {
  description = "Configuration for container image"
  type = object({
    command           = optional(list(string))
    entry_point       = optional(list(string))
    working_directory = optional(string)
  })
  default = null
}

variable "event_source_mappings" {
  description = "List of event source mappings"
  type = list(object({
    event_source_arn                   = string
    starting_position                  = optional(string, "LATEST")
    batch_size                         = optional(number, 10)
    enabled                            = optional(bool, true)
    maximum_batching_window_in_seconds = optional(number)
    maximum_record_age_in_seconds      = optional(number)
    maximum_retry_attempts             = optional(number)
    parallelization_factor             = optional(number)
    function_response_types            = optional(list(string))
    destination_config = optional(object({
      on_failure_destination_arn = string
    }))
    filter_criteria = optional(object({
      filters = list(object({
        pattern = string
      }))
    }))
  }))
  default = []
}

variable "permissions" {
  description = "List of Lambda permissions"
  type = list(object({
    statement_id   = string
    principal      = string
    source_arn     = optional(string)
    source_account = optional(string)
  }))
  default = []
}

variable "tags" {
  description = "Tags to apply to resources"
  type        = map(string)
  default     = {}
}

variable "create_log_group" {
  description = "Whether to create CloudWatch Log Group"
  type        = bool
  default     = true
}

variable "log_retention_days" {
  description = "CloudWatch Log Group retention in days"
  type        = number
  default     = 14
}
