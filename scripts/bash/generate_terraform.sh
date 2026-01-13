#!/bin/bash

# Generate Terraform configuration from extracted AWS resources
# Usage: ./generate_terraform.sh

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$(dirname "$SCRIPT_DIR")")"
CONFIG_FILE="${PROJECT_ROOT}/config/config.json"
SOURCE_DIR="${PROJECT_ROOT}/output/source"
TERRAFORM_OUTPUT="${PROJECT_ROOT}/output/terraform"
TERRAFORM_ENV="${PROJECT_ROOT}/scripts/terraform/environments/target"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

print_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Function to check dependencies
check_dependencies() {
    if ! command -v jq &> /dev/null; then
        print_error "jq is not installed."
        exit 1
    fi

    if ! command -v python3 &> /dev/null; then
        print_error "python3 is not installed."
        exit 1
    fi
}

# Read config
read_config() {
    if [ ! -f "$CONFIG_FILE" ]; then
        print_error "Config file not found: $CONFIG_FILE"
        exit 1
    fi

    TARGET_PROFILE=$(jq -r '.target_account.profile' "$CONFIG_FILE")
    TARGET_REGION=$(jq -r '.target_account.region' "$CONFIG_FILE")
    TARGET_ACCOUNT_ID=$(jq -r '.target_account.account_id' "$CONFIG_FILE")

    print_info "Target profile: $TARGET_PROFILE"
    print_info "Target region: $TARGET_REGION"
}

# Create Terraform directory structure
create_terraform_structure() {
    print_info "Creating Terraform directory structure..."

    mkdir -p "$TERRAFORM_ENV"
    mkdir -p "${TERRAFORM_OUTPUT}/lambda"
    mkdir -p "${TERRAFORM_OUTPUT}/glue"
    mkdir -p "${TERRAFORM_OUTPUT}/sqs"
    mkdir -p "${TERRAFORM_OUTPUT}/sns"
}

# Generate provider configuration
generate_provider() {
    print_info "Generating provider.tf..."

    cat > "${TERRAFORM_ENV}/provider.tf" <<EOF
terraform {
  required_version = ">= 1.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }

  # Uncomment to use S3 backend for state management
  # backend "s3" {
  #   bucket = "your-terraform-state-bucket"
  #   key    = "aws-migration/terraform.tfstate"
  #   region = "${TARGET_REGION}"
  #   encrypt = true
  # }
}

provider "aws" {
  region  = var.aws_region
  profile = var.aws_profile

  default_tags {
    tags = var.default_tags
  }
}
EOF
}

# Generate variables file
generate_variables() {
    print_info "Generating variables.tf..."

    cat > "${TERRAFORM_ENV}/variables.tf" <<EOF
variable "aws_region" {
  description = "AWS region for resources"
  type        = string
  default     = "${TARGET_REGION}"
}

variable "aws_profile" {
  description = "AWS CLI profile to use"
  type        = string
  default     = "${TARGET_PROFILE}"
}

variable "account_id" {
  description = "AWS account ID"
  type        = string
  default     = "${TARGET_ACCOUNT_ID}"
}

variable "default_tags" {
  description = "Default tags for all resources"
  type        = map(string)
  default = $(jq -c '.migration_options.tags' "$CONFIG_FILE")
}

variable "lambda_role_arn" {
  description = "IAM role ARN for Lambda functions"
  type        = string
  # TODO: Update with actual IAM role ARN in target account
}

variable "glue_role_arn" {
  description = "IAM role ARN for Glue jobs"
  type        = string
  # TODO: Update with actual IAM role ARN in target account
}
EOF
}

# Generate Lambda Terraform
generate_lambda_terraform() {
    if [ "$(jq -r '.resources.lambda.enabled' "$CONFIG_FILE")" == "true" ]; then
        print_info "Generating Lambda Terraform configuration..."

        cat > "${TERRAFORM_ENV}/lambda.tf" <<'EOF'
# Lambda Functions

module "lambda_functions" {
  source = "../../modules/lambda"

  for_each = local.lambda_functions

  function_name    = each.value.function_name
  code_path        = each.value.code_path
  handler          = each.value.handler
  runtime          = each.value.runtime
  role_arn         = var.lambda_role_arn
  timeout          = each.value.timeout
  memory_size      = each.value.memory_size
  description      = each.value.description

  environment_variables = each.value.environment_variables
  vpc_config           = each.value.vpc_config
  layers               = each.value.layers
  tracing_mode         = each.value.tracing_mode

  event_source_mappings = each.value.event_source_mappings
  permissions          = each.value.permissions

  tags = var.default_tags
}
EOF

        # Generate locals.tf for Lambda data
        python3 <<PYTHON_SCRIPT
import json
import os

source_dir = "${SOURCE_DIR}/lambda"
all_functions_file = os.path.join(source_dir, "all_functions.json")

if os.path.exists(all_functions_file):
    with open(all_functions_file, 'r') as f:
        functions = json.load(f)

    lambda_locals = {}

    for func in functions:
        config = func.get('Configuration', {})
        func_name = config.get('FunctionName', func.get('FunctionName', ''))

        # Build function configuration
        func_config = {
            'function_name': func_name,
            'code_path': func.get('CodePath', '').replace('\\\\', '/'),
            'handler': config.get('Handler', 'index.handler'),
            'runtime': config.get('Runtime', 'python3.9'),
            'timeout': config.get('Timeout', 3),
            'memory_size': config.get('MemorySize', 128),
            'description': config.get('Description', ''),
            'environment_variables': config.get('Environment', {}).get('Variables', {}),
            'vpc_config': None,
            'layers': [layer['Arn'] for layer in func.get('Layers', [])],
            'tracing_mode': config.get('TracingConfig', {}).get('Mode'),
            'event_source_mappings': func.get('EventSourceMappings', []),
            'permissions': []
        }

        # VPC config
        if 'VpcConfig' in config and config['VpcConfig'].get('SubnetIds'):
            func_config['vpc_config'] = {
                'subnet_ids': config['VpcConfig'].get('SubnetIds', []),
                'security_group_ids': config['VpcConfig'].get('SecurityGroupIds', [])
            }

        lambda_locals[func_name] = func_config

    # Write to locals file
    with open('${TERRAFORM_ENV}/locals_lambda.tf', 'w') as f:
        f.write('locals {\n')
        f.write('  lambda_functions = ' + json.dumps(lambda_locals, indent=4) + '\n')
        f.write('}\n')

    print(f"Generated Terraform configuration for {len(lambda_locals)} Lambda functions")
PYTHON_SCRIPT

    else
        print_warning "No Lambda functions found in ${SOURCE_DIR}/lambda"
    fi
}

# Generate Glue Terraform
generate_glue_terraform() {
    if [ "$(jq -r '.resources.glue.enabled' "$CONFIG_FILE")" == "true" ]; then
        print_info "Generating Glue Terraform configuration..."

        cat > "${TERRAFORM_ENV}/glue.tf" <<'EOF'
# Glue Jobs

module "glue_jobs" {
  source = "../../modules/glue"

  for_each = local.glue_jobs

  create_job       = true
  job_name         = each.value.job_name
  role_arn         = var.glue_role_arn
  script_location  = each.value.script_location
  command_name     = each.value.command_name
  python_version   = each.value.python_version
  glue_version     = each.value.glue_version
  max_retries      = each.value.max_retries
  timeout          = each.value.timeout
  number_of_workers = each.value.number_of_workers
  worker_type      = each.value.worker_type
  default_arguments = each.value.default_arguments

  tags = var.default_tags
}

# Glue Databases

module "glue_databases" {
  source = "../../modules/glue"

  for_each = local.glue_databases

  create_database      = true
  role_arn            = var.glue_role_arn
  database_name       = each.value.database_name
  database_description = each.value.description
  database_location_uri = each.value.location_uri
  tables              = each.value.tables

  tags = var.default_tags
}
EOF

        print_info "Glue Terraform configuration generated."
    fi
}

# Generate SQS Terraform
generate_sqs_terraform() {
    if [ "$(jq -r '.resources.sqs.enabled' "$CONFIG_FILE")" == "true" ]; then
        print_info "Generating SQS Terraform configuration..."

        cat > "${TERRAFORM_ENV}/sqs.tf" <<'EOF'
# SQS Queues

module "sqs_queues" {
  source = "../../modules/sqs"

  for_each = local.sqs_queues

  queue_name                    = each.value.queue_name
  fifo_queue                    = each.value.fifo_queue
  delay_seconds                 = each.value.delay_seconds
  max_message_size              = each.value.max_message_size
  message_retention_seconds     = each.value.message_retention_seconds
  receive_wait_time_seconds     = each.value.receive_wait_time_seconds
  visibility_timeout_seconds    = each.value.visibility_timeout_seconds
  content_based_deduplication   = each.value.content_based_deduplication
  kms_master_key_id            = each.value.kms_master_key_id

  tags = var.default_tags
}
EOF

        # Generate locals for SQS
        python3 <<PYTHON_SCRIPT
import json
import os

source_dir = "${SOURCE_DIR}/sqs"
all_queues_file = os.path.join(source_dir, "all_queues.json")

if os.path.exists(all_queues_file):
    with open(all_queues_file, 'r') as f:
        queues = json.load(f)

    sqs_locals = {}

    for queue in queues:
        attrs = queue.get('Attributes', {})
        queue_name = queue.get('QueueName', '')

        queue_config = {
            'queue_name': queue_name,
            'fifo_queue': queue.get('IsFifo', False),
            'delay_seconds': int(attrs.get('DelaySeconds', 0)),
            'max_message_size': int(attrs.get('MaximumMessageSize', 262144)),
            'message_retention_seconds': int(attrs.get('MessageRetentionPeriod', 345600)),
            'receive_wait_time_seconds': int(attrs.get('ReceiveMessageWaitTimeSeconds', 0)),
            'visibility_timeout_seconds': int(attrs.get('VisibilityTimeout', 30)),
            'content_based_deduplication': attrs.get('ContentBasedDeduplication', 'false') == 'true',
            'kms_master_key_id': attrs.get('KmsMasterKeyId')
        }

        sqs_locals[queue_name] = queue_config

    with open('${TERRAFORM_ENV}/locals_sqs.tf', 'w') as f:
        f.write('locals {\n')
        f.write('  sqs_queues = ' + json.dumps(sqs_locals, indent=4) + '\n')
        f.write('}\n')

    print(f"Generated Terraform configuration for {len(sqs_locals)} SQS queues")
PYTHON_SCRIPT

    fi
}

# Generate SNS Terraform
generate_sns_terraform() {
    if [ "$(jq -r '.resources.sns.enabled' "$CONFIG_FILE")" == "true" ]; then
        print_info "Generating SNS Terraform configuration..."

        cat > "${TERRAFORM_ENV}/sns.tf" <<'EOF'
# SNS Topics

module "sns_topics" {
  source = "../../modules/sns"

  for_each = local.sns_topics

  topic_name                  = each.value.topic_name
  display_name                = each.value.display_name
  fifo_topic                  = each.value.fifo_topic
  content_based_deduplication = each.value.content_based_deduplication
  kms_master_key_id          = each.value.kms_master_key_id
  subscriptions              = each.value.subscriptions

  tags = var.default_tags
}
EOF

        # Generate locals for SNS
        python3 <<PYTHON_SCRIPT
import json
import os

source_dir = "${SOURCE_DIR}/sns"
all_topics_file = os.path.join(source_dir, "all_topics.json")

if os.path.exists(all_topics_file):
    with open(all_topics_file, 'r') as f:
        topics = json.load(f)

    sns_locals = {}

    for topic in topics:
        attrs = topic.get('Attributes', {})
        topic_name = topic.get('TopicName', '')

        # Process subscriptions
        subscriptions = []
        for sub in topic.get('Subscriptions', []):
            sub_config = {
                'protocol': sub.get('Protocol', ''),
                'endpoint': sub.get('Endpoint', ''),
                'raw_message_delivery': sub.get('Attributes', {}).get('RawMessageDelivery', 'false') == 'true'
            }

            if 'FilterPolicy' in sub.get('Attributes', {}):
                sub_config['filter_policy'] = json.dumps(sub['Attributes']['FilterPolicy'])

            subscriptions.append(sub_config)

        topic_config = {
            'topic_name': topic_name,
            'display_name': attrs.get('DisplayName'),
            'fifo_topic': topic.get('IsFifo', False),
            'content_based_deduplication': attrs.get('ContentBasedDeduplication', 'false') == 'true',
            'kms_master_key_id': attrs.get('KmsMasterKeyId'),
            'subscriptions': subscriptions
        }

        sns_locals[topic_name] = topic_config

    with open('${TERRAFORM_ENV}/locals_sns.tf', 'w') as f:
        f.write('locals {\n')
        f.write('  sns_topics = ' + json.dumps(sns_locals, indent=4) + '\n')
        f.write('}\n')

    print(f"Generated Terraform configuration for {len(sns_locals)} SNS topics")
PYTHON_SCRIPT

    fi
}

# Generate outputs
generate_outputs() {
    print_info "Generating outputs.tf..."

    cat > "${TERRAFORM_ENV}/outputs.tf" <<'EOF'
# Lambda outputs
output "lambda_function_arns" {
  description = "ARNs of Lambda functions"
  value       = { for k, v in module.lambda_functions : k => v.function_arn }
}

# Glue outputs
output "glue_job_arns" {
  description = "ARNs of Glue jobs"
  value       = { for k, v in module.glue_jobs : k => v.job_arn }
}

# SQS outputs
output "sqs_queue_arns" {
  description = "ARNs of SQS queues"
  value       = { for k, v in module.sqs_queues : k => v.queue_arn }
}

# SNS outputs
output "sns_topic_arns" {
  description = "ARNs of SNS topics"
  value       = { for k, v in module.sns_topics : k => v.topic_arn }
}
EOF
}

# Generate README for Terraform
generate_readme() {
    print_info "Generating Terraform README..."

    cat > "${TERRAFORM_ENV}/README.md" <<'EOF'
# Terraform Configuration for AWS Migration

This Terraform configuration was auto-generated from extracted AWS resources.

## Prerequisites

1. Terraform >= 1.0
2. AWS CLI configured with target account credentials
3. IAM roles for Lambda and Glue (update in variables.tf)

## Usage

1. Review and update variables in `variables.tf`:
   - Update `lambda_role_arn` with target account IAM role
   - Update `glue_role_arn` with target account IAM role
   - Verify KMS keys, VPC settings, and other account-specific resources

2. Initialize Terraform:
   ```bash
   terraform init
   ```

3. Review the plan:
   ```bash
   terraform plan
   ```

4. Apply the configuration:
   ```bash
   terraform apply
   ```

## Important Notes

- Review all configurations before applying
- Update hardcoded ARNs and IDs for target account
- Lambda deployment packages are referenced from local paths
- Upload Glue scripts to target S3 bucket before applying
- Email subscriptions for SNS will require confirmation
- Secrets and credentials need to be manually configured

## Post-Migration Steps

1. Update Lambda environment variables with target account values
2. Reconfigure SNS email subscriptions
3. Update Glue connection credentials
4. Test all functions and jobs
5. Set up monitoring and alarms
EOF
}

# Main execution
main() {
    print_info "Starting Terraform generation..."

    check_dependencies
    read_config
    create_terraform_structure

    # Generate Terraform files
    generate_provider
    generate_variables
    generate_lambda_terraform
    generate_glue_terraform
    generate_sqs_terraform
    generate_sns_terraform
    generate_outputs
    generate_readme

    print_info "Terraform configuration generated successfully!"
    print_info "Location: ${TERRAFORM_ENV}"
    print_warning "Please review and update the configuration before applying!"
}

main "$@"
