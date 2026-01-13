variable "create_job" {
  description = "Whether to create Glue job"
  type        = bool
  default     = false
}

variable "job_name" {
  description = "Name of the Glue job"
  type        = string
  default     = ""
}

variable "role_arn" {
  description = "ARN of the IAM role for Glue"
  type        = string
}

variable "command_name" {
  description = "Name of the job command (glueetl, gluestreaming, pythonshell)"
  type        = string
  default     = "glueetl"
}

variable "script_location" {
  description = "S3 path to the Glue job script"
  type        = string
  default     = ""
}

variable "python_version" {
  description = "Python version (2 or 3)"
  type        = string
  default     = "3"
}

variable "default_arguments" {
  description = "Default arguments for the job"
  type        = map(string)
  default     = {}
}

variable "description" {
  description = "Description of the Glue job"
  type        = string
  default     = ""
}

variable "connections" {
  description = "List of Glue connections"
  type        = list(string)
  default     = []
}

variable "glue_version" {
  description = "Glue version"
  type        = string
  default     = "4.0"
}

variable "max_retries" {
  description = "Maximum number of retries"
  type        = number
  default     = 0
}

variable "timeout" {
  description = "Job timeout in minutes"
  type        = number
  default     = 2880
}

variable "max_capacity" {
  description = "Maximum DPU capacity (deprecated, use number_of_workers and worker_type)"
  type        = number
  default     = null
}

variable "number_of_workers" {
  description = "Number of workers"
  type        = number
  default     = null
}

variable "worker_type" {
  description = "Worker type (Standard, G.1X, G.2X, G.025X, G.4X, G.8X)"
  type        = string
  default     = null
}

variable "security_configuration" {
  description = "Security configuration name"
  type        = string
  default     = null
}

variable "non_overridable_arguments" {
  description = "Non-overridable arguments"
  type        = map(string)
  default     = {}
}

variable "max_concurrent_runs" {
  description = "Maximum concurrent runs"
  type        = number
  default     = null
}

variable "notify_delay_after" {
  description = "Delay in minutes before sending notification"
  type        = number
  default     = null
}

# Database variables
variable "create_database" {
  description = "Whether to create Glue database"
  type        = bool
  default     = false
}

variable "database_name" {
  description = "Name of the Glue database"
  type        = string
  default     = ""
}

variable "database_description" {
  description = "Description of the Glue database"
  type        = string
  default     = ""
}

variable "database_location_uri" {
  description = "Location URI for the database"
  type        = string
  default     = null
}

variable "database_parameters" {
  description = "Database parameters"
  type        = map(string)
  default     = null
}

variable "database_permissions" {
  description = "Database permissions"
  type = list(object({
    permissions = list(string)
    principal = object({
      data_lake_principal_identifier = string
    })
  }))
  default = null
}

variable "target_database" {
  description = "Target database for resource link"
  type = object({
    catalog_id    = string
    database_name = string
  })
  default = null
}

# Tables
variable "tables" {
  description = "Map of Glue tables to create"
  type        = map(any)
  default     = {}
}

# Crawlers
variable "crawlers" {
  description = "Map of Glue crawlers to create"
  type        = map(any)
  default     = {}
}

# Connections
variable "glue_connections" {
  description = "Map of Glue connections to create"
  type        = map(any)
  default     = {}
}

# Triggers
variable "triggers" {
  description = "Map of Glue triggers to create"
  type        = map(any)
  default     = {}
}

variable "tags" {
  description = "Tags to apply to resources"
  type        = map(string)
  default     = {}
}
