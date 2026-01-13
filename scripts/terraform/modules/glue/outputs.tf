output "job_arn" {
  description = "ARN of the Glue job"
  value       = var.create_job ? aws_glue_job.this[0].arn : null
}

output "job_name" {
  description = "Name of the Glue job"
  value       = var.create_job ? aws_glue_job.this[0].name : null
}

output "database_name" {
  description = "Name of the Glue database"
  value       = var.create_database ? aws_glue_catalog_database.this[0].name : null
}

output "database_arn" {
  description = "ARN of the Glue database"
  value       = var.create_database ? aws_glue_catalog_database.this[0].arn : null
}

output "table_names" {
  description = "Names of created Glue tables"
  value       = [for table in aws_glue_catalog_table.this : table.name]
}

output "crawler_names" {
  description = "Names of created Glue crawlers"
  value       = [for crawler in aws_glue_crawler.this : crawler.name]
}

output "connection_names" {
  description = "Names of created Glue connections"
  value       = [for conn in aws_glue_connection.this : conn.name]
}

output "trigger_names" {
  description = "Names of created Glue triggers"
  value       = [for trigger in aws_glue_trigger.this : trigger.name]
}
