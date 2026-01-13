# AWS Resource Migration Toolkit

A comprehensive toolkit for migrating unmanaged AWS resources (Lambda, Glue, SQS, SNS) from one AWS account to another using Infrastructure as Code (Terraform).

## Overview

This toolkit provides an automated, three-phase approach to AWS resource migration:

1. **Extract** - Extract configurations from source AWS account
2. **Transform** - Generate Terraform Infrastructure as Code
3. **Deploy** - Apply resources to target AWS account

## Features

- **Automated Extraction**: Python scripts using boto3 to extract resource configurations
- **Infrastructure as Code**: Terraform modules for reproducible deployments
- **End-to-End Orchestration**: Bash scripts for complete workflow automation
- **Comprehensive Coverage**: Supports Lambda, Glue, SQS, and SNS resources
- **Configuration-Driven**: JSON-based configuration for flexible migrations
- **Dry-Run Support**: Test migrations before applying changes

## Project Structure

```
migrating_AWS_resources/
├── config/
│   └── config.json                 # Migration configuration
├── scripts/
│   ├── python/                     # Extraction scripts
│   │   ├── extract_lambda.py
│   │   ├── extract_glue.py
│   │   ├── extract_sqs.py
│   │   └── extract_sns.py
│   ├── terraform/
│   │   ├── modules/                # Reusable Terraform modules
│   │   │   ├── lambda/
│   │   │   ├── glue/
│   │   │   ├── sqs/
│   │   │   └── sns/
│   │   └── environments/
│   │       └── target/             # Generated Terraform configs
│   └── bash/                       # Orchestration scripts
│       ├── extract_all.sh
│       ├── generate_terraform.sh
│       └── migrate.sh              # Main orchestration script
├── output/
│   ├── source/                     # Extracted configurations
│   └── terraform/                  # Generated Terraform files
├── requirements.txt
└── README.md
```

## Prerequisites

### Required Tools

1. **Python 3.8+**
   ```bash
   python3 --version
   ```

2. **Terraform 1.0+**
   ```bash
   terraform --version
   ```

3. **AWS CLI v2**
   ```bash
   aws --version
   ```

4. **jq** (JSON processor)
   ```bash
   jq --version
   ```

### Python Dependencies

Install required Python packages:

```bash
pip install -r requirements.txt
```

### AWS Credentials

Configure AWS CLI profiles for both source and target accounts:

```bash
# Configure source account
aws configure --profile source-account

# Configure target account
aws configure --profile target-account
```

Verify access:

```bash
aws sts get-caller-identity --profile source-account
aws sts get-caller-identity --profile target-account
```

### IAM Permissions

#### Source Account Permissions

The source account profile needs read permissions for:

- `lambda:GetFunction`
- `lambda:GetFunctionConfiguration`
- `lambda:ListFunctions`
- `lambda:GetPolicy`
- `lambda:ListEventSourceMappings`
- `glue:GetJob`
- `glue:GetJobs`
- `glue:GetDatabase`
- `glue:GetDatabases`
- `glue:GetTable`
- `glue:GetTables`
- `glue:GetCrawler`
- `glue:GetCrawlers`
- `glue:GetConnection`
- `glue:GetConnections`
- `glue:GetTrigger`
- `glue:GetTriggers`
- `sqs:ListQueues`
- `sqs:GetQueueAttributes`
- `sqs:ListQueueTags`
- `sns:ListTopics`
- `sns:GetTopicAttributes`
- `sns:ListSubscriptionsByTopic`
- `sns:GetSubscriptionAttributes`
- `sns:ListTagsForResource`
- `s3:GetObject` (for downloading Lambda code and Glue scripts)

#### Target Account Permissions

The target account profile needs permissions to create and manage:

- Lambda functions and related resources
- Glue jobs, databases, and crawlers
- SQS queues
- SNS topics and subscriptions
- IAM roles (or use existing roles)
- CloudWatch Log Groups
- KMS keys (if using encryption)

## Configuration

### 1. Edit `config/config.json`

```json
{
  "source_account": {
    "profile": "source-account",
    "region": "us-east-1",
    "account_id": "123456789012"
  },
  "target_account": {
    "profile": "target-account",
    "region": "us-east-1",
    "account_id": "987654321098"
  },
  "s3_bucket_for_artifacts": {
    "source": "migration-artifacts-source",
    "target": "migration-artifacts-target"
  },
  "resources": {
    "lambda": {
      "enabled": true,
      "function_names": []
    },
    "glue": {
      "enabled": true,
      "job_names": [],
      "database_names": []
    },
    "sqs": {
      "enabled": true,
      "queue_names": []
    },
    "sns": {
      "enabled": true,
      "topic_names": []
    }
  },
  "migration_options": {
    "dry_run": true,
    "backup_enabled": true,
    "tags": {
      "MigratedFrom": "source-account",
      "MigrationDate": "2025-12-30",
      "ManagedBy": "terraform"
    }
  }
}
```

### Configuration Options

- **source_account/target_account**: AWS account details
- **resources**: Enable/disable specific resource types; leave arrays empty to migrate all
- **migration_options.dry_run**: Set to `false` to enable actual deployment
- **migration_options.tags**: Default tags applied to all resources

## Usage

### Quick Start - Complete Migration

Run the entire migration workflow:

```bash
cd scripts/bash
chmod +x migrate.sh
./migrate.sh all
```

### Step-by-Step Migration

#### Step 1: Extract Resources

Extract configurations from the source account:

```bash
./migrate.sh extract
```

Output will be saved to `output/source/` with the following structure:
- `lambda/` - Function configurations and deployment packages
- `glue/` - Job configurations, scripts, databases, and tables
- `sqs/` - Queue configurations
- `sns/` - Topic configurations and subscriptions

#### Step 2: Generate Terraform

Generate Terraform configuration from extracted data:

```bash
./migrate.sh generate
```

This creates Terraform files in `scripts/terraform/environments/target/`:
- `provider.tf` - AWS provider configuration
- `variables.tf` - Input variables
- `lambda.tf`, `glue.tf`, `sqs.tf`, `sns.tf` - Resource definitions
- `locals_*.tf` - Resource-specific data
- `outputs.tf` - Output values

#### Step 3: Review and Customize

**IMPORTANT**: Review and update the generated Terraform configuration:

1. **IAM Roles**: Update Lambda and Glue role ARNs in `variables.tf`
   ```hcl
   variable "lambda_role_arn" {
     default = "arn:aws:iam::TARGET_ACCOUNT:role/lambda-execution-role"
   }
   ```

2. **Environment Variables**: Review Lambda environment variables for secrets/credentials

3. **VPC Configuration**: Verify subnet IDs and security group IDs for target account

4. **KMS Keys**: Update KMS key IDs for encryption

5. **S3 Paths**: Upload Glue scripts to target S3 bucket and update paths

6. **Dependencies**: Ensure DLQ references and SNS subscriptions are correct

#### Step 4: Plan

Review what Terraform will create:

```bash
./migrate.sh plan
```

Review the plan output carefully. Look for:
- Resources to be created
- Any errors or warnings
- Resource dependencies

#### Step 5: Apply

Deploy resources to the target account:

```bash
# Make sure dry_run is set to false in config.json
./migrate.sh apply
```

Or auto-approve (use with caution):

```bash
./migrate.sh apply --yes
```

### Individual Operations

Run individual extraction scripts:

```bash
# Extract only Lambda functions
python3 scripts/python/extract_lambda.py source-account us-east-1 output/source

# Extract specific Lambda functions
python3 scripts/python/extract_lambda.py source-account us-east-1 output/source function1 function2

# Extract Glue jobs and databases
python3 scripts/python/extract_glue.py source-account us-east-1 output/source job1 --databases db1 db2

# Extract SQS queues
python3 scripts/python/extract_sqs.py source-account us-east-1 output/source

# Extract SNS topics
python3 scripts/python/extract_sns.py source-account us-east-1 output/source
```

## Post-Migration Steps

After successful deployment:

### 1. Verify Resources

```bash
# List Lambda functions
aws lambda list-functions --profile target-account

# List Glue jobs
aws glue get-jobs --profile target-account

# List SQS queues
aws sqs list-queues --profile target-account

# List SNS topics
aws sns list-topics --profile target-account
```

### 2. Update Configurations

- **Lambda Environment Variables**: Update with target account values
- **Glue Connections**: Reconfigure database connection credentials
- **SNS Email Subscriptions**: Confirm email subscriptions
- **Cross-Account References**: Update any ARNs pointing to source account

### 3. Testing

- Test Lambda functions with sample events
- Run Glue jobs manually to verify functionality
- Send test messages to SQS queues
- Publish test messages to SNS topics

### 4. Monitoring

- Set up CloudWatch alarms
- Configure Lambda function metrics
- Enable Glue job monitoring
- Set up SQS/SNS monitoring

### 5. Cutover

- Update application endpoints to use target account resources
- Update DNS entries if applicable
- Redirect traffic to new resources
- Monitor for errors

## Troubleshooting

### Common Issues

#### 1. Authentication Errors

```
Error: Cannot authenticate with AWS profile
```

**Solution**: Verify AWS credentials are configured correctly:
```bash
aws sts get-caller-identity --profile your-profile
```

#### 2. Permission Denied

```
Error: AccessDenied when calling GetFunction
```

**Solution**: Ensure IAM permissions are correctly configured for the profile.

#### 3. Terraform Plan Errors

```
Error: Missing required argument "role_arn"
```

**Solution**: Update `variables.tf` with correct IAM role ARNs for the target account.

#### 4. Lambda Code Download Fails

```
Error: Failed to download code for function
```

**Solution**: Check S3 bucket permissions and ensure the function deployment package is accessible.

#### 5. Glue Script Not Found

```
Error: Script location not accessible
```

**Solution**: Upload Glue scripts to target S3 bucket before applying Terraform.

### Debug Mode

Enable verbose output:

```bash
# For Python scripts
export AWS_DEBUG=true
python3 scripts/python/extract_lambda.py ...

# For Terraform
export TF_LOG=DEBUG
terraform plan
```

## Best Practices

1. **Always Use Version Control**: Commit extracted configurations and Terraform code to Git

2. **Test in Non-Production First**: Run migration on dev/staging environments before production

3. **Incremental Migration**: Migrate resources in small batches rather than all at once

4. **Backup**: Keep backups of extracted configurations and source account state

5. **Use Workspaces**: Use Terraform workspaces for managing multiple environments

6. **State Management**: Use S3 backend for Terraform state in production:
   ```hcl
   backend "s3" {
     bucket = "terraform-state-bucket"
     key    = "migration/terraform.tfstate"
     region = "us-east-1"
   }
   ```

7. **Secrets Management**: Use AWS Secrets Manager or Parameter Store for sensitive data

8. **Documentation**: Document customizations and manual steps required

## Limitations

1. **Stateless Migration**: SQS messages are not migrated (queues are ephemeral)

2. **Manual Steps Required**:
   - SNS email subscriptions require re-confirmation
   - Glue connection passwords must be manually configured
   - Lambda environment secrets need manual update

3. **Account-Specific Resources**:
   - IAM roles and policies must be recreated
   - KMS keys must exist in target account
   - VPC resources must be pre-configured

4. **No Rollback**: Terraform destroy is needed to rollback changes

5. **Lambda Layers**: External layers may need to be published in target account

## Security Considerations

- Never commit AWS credentials to version control
- Use IAM roles with least privilege
- Enable encryption for SQS and SNS where applicable
- Rotate credentials after migration
- Review resource policies and access controls
- Enable CloudTrail logging for audit trail
- Use VPC endpoints for private connectivity

## Contributing

Feel free to enhance this toolkit:

1. Add support for additional AWS services
2. Improve error handling and logging
3. Add validation and pre-flight checks
4. Create unit tests for extraction scripts
5. Enhance Terraform modules with additional features

## License

This toolkit is provided as-is for educational and migration purposes.

## Support

For issues and questions:
- Review the troubleshooting section
- Check Terraform and AWS documentation
- Verify IAM permissions
- Enable debug logging for detailed error messages

## Changelog

### Version 1.0.0 (2025-12-30)
- Initial release
- Support for Lambda, Glue, SQS, SNS
- Python extraction scripts
- Terraform modules
- Bash orchestration
- Configuration-driven workflow
