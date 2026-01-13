# Quick Start Guide - AWS Resource Migration

Get started with migrating your AWS resources in 5 minutes.

## Prerequisites Checklist

- [ ] Python 3.8+ installed
- [ ] Terraform 1.0+ installed
- [ ] AWS CLI v2 installed and configured
- [ ] jq installed
- [ ] AWS credentials configured for both accounts

## Installation

### 1. Install Dependencies

```bash
# Install Python packages
pip install -r requirements.txt

# Verify installations
python3 --version
terraform --version
aws --version
jq --version
```

### 2. Configure AWS Profiles

```bash
# Set up source account profile
aws configure --profile source-account
# Enter: Access Key ID, Secret Access Key, Region, Output format

# Set up target account profile
aws configure --profile target-account
# Enter: Access Key ID, Secret Access Key, Region, Output format

# Test authentication
aws sts get-caller-identity --profile source-account
aws sts get-caller-identity --profile target-account
```

### 3. Update Configuration

Edit `config/config.json`:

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
  "migration_options": {
    "dry_run": true
  }
}
```

## Migration Workflow

### Option 1: One-Command Migration

```bash
cd scripts/bash
chmod +x *.sh
./migrate.sh all
```

This will:
1. Extract all resources from source account
2. Generate Terraform configuration
3. Create a Terraform plan
4. Show you what will be created (dry-run mode)

### Option 2: Step-by-Step Migration

#### Step 1: Extract Resources

```bash
./migrate.sh extract
```

**What happens:**
- Connects to source AWS account
- Extracts Lambda, Glue, SQS, SNS configurations
- Downloads Lambda code packages
- Downloads Glue scripts
- Saves everything to `output/source/`

**Output:**
```
output/source/
├── lambda/
│   ├── all_functions.json
│   ├── configs/
│   └── code/
├── glue/
│   ├── all_jobs.json
│   ├── jobs/
│   ├── databases/
│   └── scripts/
├── sqs/
│   └── all_queues.json
└── sns/
    └── all_topics.json
```

#### Step 2: Generate Terraform

```bash
./migrate.sh generate
```

**What happens:**
- Reads extracted configurations
- Generates Terraform code
- Creates reusable modules
- Outputs to `scripts/terraform/environments/target/`

**Output:**
```
scripts/terraform/environments/target/
├── provider.tf
├── variables.tf
├── lambda.tf
├── glue.tf
├── sqs.tf
├── sns.tf
├── locals_*.tf
└── outputs.tf
```

#### Step 3: Review Configuration

**CRITICAL STEP:** Edit `scripts/terraform/environments/target/variables.tf`

Update these values:
```hcl
variable "lambda_role_arn" {
  default = "arn:aws:iam::TARGET_ACCOUNT:role/your-lambda-role"
}

variable "glue_role_arn" {
  default = "arn:aws:iam::TARGET_ACCOUNT:role/your-glue-role"
}
```

#### Step 4: Plan

```bash
./migrate.sh plan
```

**Review:**
- Number of resources to be created
- Resource names and configurations
- Any warnings or errors

**Example output:**
```
Plan: 15 to add, 0 to change, 0 to destroy.
```

#### Step 5: Apply (Deploy)

**First, disable dry-run mode** in `config/config.json`:
```json
{
  "migration_options": {
    "dry_run": false
  }
}
```

**Then apply:**
```bash
./migrate.sh apply
```

**Confirm when prompted:**
```
Are you sure you want to continue? (yes/no): yes
```

## Verification

### Check Deployed Resources

```bash
# Lambda functions
aws lambda list-functions --profile target-account --region us-east-1

# Glue jobs
aws glue get-jobs --profile target-account --region us-east-1

# SQS queues
aws sqs list-queues --profile target-account --region us-east-1

# SNS topics
aws sns list-topics --profile target-account --region us-east-1
```

### Test Lambda Function

```bash
# Invoke a Lambda function
aws lambda invoke \
  --function-name your-function-name \
  --profile target-account \
  --region us-east-1 \
  response.json

cat response.json
```

### Test SQS Queue

```bash
# Send a test message
aws sqs send-message \
  --queue-url https://sqs.us-east-1.amazonaws.com/ACCOUNT/queue-name \
  --message-body "Test message" \
  --profile target-account
```

## Common First-Time Issues

### Issue 1: IAM Role Not Found

**Error:**
```
Error: Role arn:aws:iam::XXX:role/lambda-role not found
```

**Fix:**
Create the IAM role in the target account first, then update `variables.tf`.

### Issue 2: Subnet Not Found

**Error:**
```
Error: Subnet subnet-xxx not found
```

**Fix:**
Update VPC configuration in the generated Terraform files with target account subnet IDs.

### Issue 3: KMS Key Access Denied

**Error:**
```
Error: Access denied to KMS key
```

**Fix:**
Create or grant access to KMS keys in target account, or remove encryption temporarily.

### Issue 4: S3 Script Location Not Found

**Error:**
```
Error: Glue script not found at s3://bucket/path
```

**Fix:**
Upload Glue scripts to target S3 bucket before applying Terraform.

## Next Steps

After successful migration:

1. **Update Environment Variables:**
   - Review Lambda environment variables
   - Update database connection strings
   - Update API endpoints

2. **Configure Monitoring:**
   - Set up CloudWatch alarms
   - Enable X-Ray tracing
   - Configure SNS notifications

3. **Test Functionality:**
   - Run end-to-end tests
   - Verify integrations
   - Check logs for errors

4. **Update Application:**
   - Point applications to new resources
   - Update configuration files
   - Test in staging before production

## Tips for Success

1. **Start Small:** Migrate 1-2 resources first to test the process
2. **Use Dry Run:** Always run with `dry_run: true` first
3. **Review Everything:** Check generated Terraform before applying
4. **Keep Backups:** Save extracted configurations
5. **Document Changes:** Note any manual customizations

## Getting Help

If you encounter issues:

1. Check the main README.md troubleshooting section
2. Review Terraform error messages carefully
3. Enable debug mode: `export TF_LOG=DEBUG`
4. Verify AWS permissions
5. Check CloudTrail logs for denied actions

## Example: Migrating a Single Lambda Function

```bash
# 1. Update config to migrate only one function
# Edit config/config.json:
{
  "resources": {
    "lambda": {
      "enabled": true,
      "function_names": ["my-function"]
    },
    "glue": { "enabled": false },
    "sqs": { "enabled": false },
    "sns": { "enabled": false }
  }
}

# 2. Run migration
./migrate.sh all

# 3. Verify
aws lambda get-function --function-name my-function --profile target-account
```

## Cleanup (If Needed)

To remove deployed resources:

```bash
cd scripts/terraform/environments/target
terraform destroy
```

**Warning:** This will delete all resources created by Terraform!

---

You're now ready to migrate AWS resources! Start with the extraction step and work through each phase carefully.
