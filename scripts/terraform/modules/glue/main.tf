terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

# Glue Job
resource "aws_glue_job" "this" {
  count = var.create_job ? 1 : 0

  name     = var.job_name
  role_arn = var.role_arn

  command {
    name            = var.command_name
    script_location = var.script_location
    python_version  = var.python_version
  }

  default_arguments = var.default_arguments

  description              = var.description
  connections              = var.connections
  glue_version            = var.glue_version
  max_retries             = var.max_retries
  timeout                 = var.timeout
  max_capacity            = var.max_capacity
  number_of_workers       = var.number_of_workers
  worker_type             = var.worker_type
  security_configuration  = var.security_configuration
  non_overridable_arguments = var.non_overridable_arguments

  dynamic "execution_property" {
    for_each = var.max_concurrent_runs != null ? [1] : []
    content {
      max_concurrent_runs = var.max_concurrent_runs
    }
  }

  dynamic "notification_property" {
    for_each = var.notify_delay_after != null ? [1] : []
    content {
      notify_delay_after = var.notify_delay_after
    }
  }

  tags = merge(
    var.tags,
    {
      Name = var.job_name
    }
  )
}

# Glue Database
resource "aws_glue_catalog_database" "this" {
  count = var.create_database ? 1 : 0

  name        = var.database_name
  description = var.database_description

  dynamic "create_table_default_permission" {
    for_each = var.database_permissions != null ? var.database_permissions : []
    content {
      permissions = create_table_default_permission.value.permissions

      dynamic "principal" {
        for_each = [create_table_default_permission.value.principal]
        content {
          data_lake_principal_identifier = principal.value.data_lake_principal_identifier
        }
      }
    }
  }

  location_uri = var.database_location_uri

  parameters = var.database_parameters

  dynamic "target_database" {
    for_each = var.target_database != null ? [var.target_database] : []
    content {
      catalog_id    = target_database.value.catalog_id
      database_name = target_database.value.database_name
    }
  }
}

# Glue Catalog Table
resource "aws_glue_catalog_table" "this" {
  for_each = var.tables

  database_name = var.create_database ? aws_glue_catalog_database.this[0].name : var.database_name
  name          = each.value.name
  description   = lookup(each.value, "description", null)
  table_type    = lookup(each.value, "table_type", "EXTERNAL_TABLE")
  parameters    = lookup(each.value, "parameters", null)
  owner         = lookup(each.value, "owner", null)
  retention     = lookup(each.value, "retention", null)
  view_original_text = lookup(each.value, "view_original_text", null)
  view_expanded_text = lookup(each.value, "view_expanded_text", null)

  dynamic "storage_descriptor" {
    for_each = lookup(each.value, "storage_descriptor", null) != null ? [each.value.storage_descriptor] : []
    content {
      location      = lookup(storage_descriptor.value, "location", null)
      input_format  = lookup(storage_descriptor.value, "input_format", null)
      output_format = lookup(storage_descriptor.value, "output_format", null)
      compressed    = lookup(storage_descriptor.value, "compressed", null)
      number_of_buckets = lookup(storage_descriptor.value, "number_of_buckets", null)
      parameters    = lookup(storage_descriptor.value, "parameters", null)
      stored_as_sub_directories = lookup(storage_descriptor.value, "stored_as_sub_directories", null)

      dynamic "columns" {
        for_each = lookup(storage_descriptor.value, "columns", [])
        content {
          name    = columns.value.name
          type    = columns.value.type
          comment = lookup(columns.value, "comment", null)
        }
      }

      dynamic "ser_de_info" {
        for_each = lookup(storage_descriptor.value, "ser_de_info", null) != null ? [storage_descriptor.value.ser_de_info] : []
        content {
          name                  = lookup(ser_de_info.value, "name", null)
          serialization_library = lookup(ser_de_info.value, "serialization_library", null)
          parameters            = lookup(ser_de_info.value, "parameters", null)
        }
      }

      dynamic "sort_columns" {
        for_each = lookup(storage_descriptor.value, "sort_columns", [])
        content {
          column     = sort_columns.value.column
          sort_order = sort_columns.value.sort_order
        }
      }

      dynamic "skewed_info" {
        for_each = lookup(storage_descriptor.value, "skewed_info", null) != null ? [storage_descriptor.value.skewed_info] : []
        content {
          skewed_column_names               = lookup(skewed_info.value, "skewed_column_names", null)
          skewed_column_values              = lookup(skewed_info.value, "skewed_column_values", null)
          skewed_column_value_location_maps = lookup(skewed_info.value, "skewed_column_value_location_maps", null)
        }
      }
    }
  }

  dynamic "partition_keys" {
    for_each = lookup(each.value, "partition_keys", [])
    content {
      name    = partition_keys.value.name
      type    = partition_keys.value.type
      comment = lookup(partition_keys.value, "comment", null)
    }
  }
}

# Glue Crawler
resource "aws_glue_crawler" "this" {
  for_each = var.crawlers

  database_name = var.create_database ? aws_glue_catalog_database.this[0].name : var.database_name
  name          = each.value.name
  role          = var.role_arn

  description = lookup(each.value, "description", null)
  classifiers = lookup(each.value, "classifiers", null)
  configuration = lookup(each.value, "configuration", null)
  schedule      = lookup(each.value, "schedule", null)
  table_prefix  = lookup(each.value, "table_prefix", null)
  security_configuration = lookup(each.value, "security_configuration", null)

  dynamic "s3_target" {
    for_each = lookup(each.value, "s3_targets", [])
    content {
      path                = s3_target.value.path
      connection_name     = lookup(s3_target.value, "connection_name", null)
      exclusions          = lookup(s3_target.value, "exclusions", null)
      sample_size         = lookup(s3_target.value, "sample_size", null)
      event_queue_arn     = lookup(s3_target.value, "event_queue_arn", null)
      dlq_event_queue_arn = lookup(s3_target.value, "dlq_event_queue_arn", null)
    }
  }

  dynamic "jdbc_target" {
    for_each = lookup(each.value, "jdbc_targets", [])
    content {
      connection_name = jdbc_target.value.connection_name
      path            = jdbc_target.value.path
      exclusions      = lookup(jdbc_target.value, "exclusions", null)
    }
  }

  dynamic "dynamodb_target" {
    for_each = lookup(each.value, "dynamodb_targets", [])
    content {
      path      = dynamodb_target.value.path
      scan_all  = lookup(dynamodb_target.value, "scan_all", null)
      scan_rate = lookup(dynamodb_target.value, "scan_rate", null)
    }
  }

  dynamic "schema_change_policy" {
    for_each = lookup(each.value, "schema_change_policy", null) != null ? [each.value.schema_change_policy] : []
    content {
      delete_behavior = lookup(schema_change_policy.value, "delete_behavior", "DEPRECATE_IN_DATABASE")
      update_behavior = lookup(schema_change_policy.value, "update_behavior", "UPDATE_IN_DATABASE")
    }
  }

  dynamic "recrawl_policy" {
    for_each = lookup(each.value, "recrawl_policy", null) != null ? [each.value.recrawl_policy] : []
    content {
      recrawl_behavior = lookup(recrawl_policy.value, "recrawl_behavior", "CRAWL_EVERYTHING")
    }
  }

  dynamic "lineage_configuration" {
    for_each = lookup(each.value, "lineage_configuration", null) != null ? [each.value.lineage_configuration] : []
    content {
      crawler_lineage_settings = lookup(lineage_configuration.value, "crawler_lineage_settings", "DISABLE")
    }
  }

  tags = var.tags
}

# Glue Connection
resource "aws_glue_connection" "this" {
  for_each = var.glue_connections

  connection_properties = each.value.connection_properties
  name                  = each.value.name
  connection_type       = lookup(each.value, "connection_type", "JDBC")
  description           = lookup(each.value, "description", null)
  match_criteria        = lookup(each.value, "match_criteria", null)

  dynamic "physical_connection_requirements" {
    for_each = lookup(each.value, "physical_connection_requirements", null) != null ? [each.value.physical_connection_requirements] : []
    content {
      availability_zone      = lookup(physical_connection_requirements.value, "availability_zone", null)
      security_group_id_list = lookup(physical_connection_requirements.value, "security_group_id_list", null)
      subnet_id              = lookup(physical_connection_requirements.value, "subnet_id", null)
    }
  }

  tags = var.tags
}

# Glue Trigger
resource "aws_glue_trigger" "this" {
  for_each = var.triggers

  name     = each.value.name
  type     = each.value.type
  enabled  = lookup(each.value, "enabled", true)
  description = lookup(each.value, "description", null)
  schedule = lookup(each.value, "schedule", null)
  workflow_name = lookup(each.value, "workflow_name", null)
  start_on_creation = lookup(each.value, "start_on_creation", true)

  dynamic "actions" {
    for_each = each.value.actions
    content {
      job_name               = lookup(actions.value, "job_name", null)
      crawler_name           = lookup(actions.value, "crawler_name", null)
      timeout                = lookup(actions.value, "timeout", null)
      security_configuration = lookup(actions.value, "security_configuration", null)
      arguments              = lookup(actions.value, "arguments", null)

      dynamic "notification_property" {
        for_each = lookup(actions.value, "notification_property", null) != null ? [actions.value.notification_property] : []
        content {
          notify_delay_after = notification_property.value.notify_delay_after
        }
      }
    }
  }

  dynamic "predicate" {
    for_each = lookup(each.value, "predicate", null) != null ? [each.value.predicate] : []
    content {
      logical = lookup(predicate.value, "logical", "AND")

      dynamic "conditions" {
        for_each = predicate.value.conditions
        content {
          job_name         = lookup(conditions.value, "job_name", null)
          state            = lookup(conditions.value, "state", null)
          crawler_name     = lookup(conditions.value, "crawler_name", null)
          crawl_state      = lookup(conditions.value, "crawl_state", null)
          logical_operator = lookup(conditions.value, "logical_operator", "EQUALS")
        }
      }
    }
  }

  dynamic "event_batching_condition" {
    for_each = lookup(each.value, "event_batching_condition", null) != null ? [each.value.event_batching_condition] : []
    content {
      batch_size   = event_batching_condition.value.batch_size
      batch_window = lookup(event_batching_condition.value, "batch_window", null)
    }
  }

  tags = var.tags
}
