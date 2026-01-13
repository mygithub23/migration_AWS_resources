# AWS Migration Workflow - Visual Guide

## Complete Migration Workflow

```
┌─────────────────────────────────────────────────────────────────────────┐
│                         PHASE 1: EXTRACTION                              │
└─────────────────────────────────────────────────────────────────────────┘

   ┌──────────────────┐
   │  Source AWS      │
   │  Account         │
   │  ┌────────────┐  │
   │  │  Lambda    │  │
   │  │  Glue      │  │
   │  │  SQS       │  │
   │  │  SNS       │  │
   │  └────────────┘  │
   └────────┬─────────┘
            │
            │ boto3 API calls
            │
   ┌────────▼─────────────────────────────────────┐
   │  Python Extraction Scripts                   │
   │  ┌─────────────────────────────────────────┐ │
   │  │ extract_lambda.py                       │ │
   │  │  - Get function configs                 │ │
   │  │  - Download .zip packages               │ │
   │  │  - Extract layers, VPC, triggers        │ │
   │  └─────────────────────────────────────────┘ │
   │  ┌─────────────────────────────────────────┐ │
   │  │ extract_glue.py                         │ │
   │  │  - Get job configs                      │ │
   │  │  - Download scripts from S3             │ │
   │  │  - Extract databases & tables           │ │
   │  └─────────────────────────────────────────┘ │
   │  ┌─────────────────────────────────────────┐ │
   │  │ extract_sqs.py                          │ │
   │  │  - Get queue attributes                 │ │
   │  │  - Extract DLQ relationships            │ │
   │  └─────────────────────────────────────────┘ │
   │  ┌─────────────────────────────────────────┐ │
   │  │ extract_sns.py                          │ │
   │  │  - Get topic configs                    │ │
   │  │  - Extract subscriptions                │ │
   │  └─────────────────────────────────────────┘ │
   └──────────────────┬───────────────────────────┘
                      │
                      │ JSON output
                      │
   ┌──────────────────▼───────────────────────────┐
   │  output/source/                              │
   │  ├── lambda/                                 │
   │  │   ├── all_functions.json                 │
   │  │   ├── configs/func1.json                 │
   │  │   └── code/func1.zip                     │
   │  ├── glue/                                   │
   │  │   ├── all_jobs.json                      │
   │  │   ├── jobs/job1.json                     │
   │  │   └── scripts/job1.py                    │
   │  ├── sqs/                                    │
   │  │   ├── all_queues.json                    │
   │  │   └── queues/queue1.json                 │
   │  └── sns/                                    │
   │      ├── all_topics.json                    │
   │      └── topics/topic1.json                 │
   └──────────────────────────────────────────────┘

┌─────────────────────────────────────────────────────────────────────────┐
│                      PHASE 2: TRANSFORMATION                             │
└─────────────────────────────────────────────────────────────────────────┘

   ┌──────────────────────────────────────────────┐
   │  Terraform Generator (Bash + Python)         │
   │  ┌────────────────────────────────────────┐  │
   │  │ generate_terraform.sh                  │  │
   │  │  - Read extracted JSON configs         │  │
   │  │  - Transform to Terraform HCL          │  │
   │  │  - Generate provider & variables       │  │
   │  │  - Create resource definitions         │  │
   │  └────────────────────────────────────────┘  │
   └─────────────────┬────────────────────────────┘
                     │
                     │ HCL files
                     │
   ┌─────────────────▼─────────────────────────────────┐
   │  scripts/terraform/environments/target/           │
   │  ├── provider.tf      # AWS provider config      │
   │  ├── variables.tf     # Input variables          │
   │  ├── lambda.tf        # Lambda module calls      │
   │  ├── glue.tf          # Glue module calls        │
   │  ├── sqs.tf           # SQS module calls         │
   │  ├── sns.tf           # SNS module calls         │
   │  ├── locals_lambda.tf # Lambda data              │
   │  ├── locals_sqs.tf    # SQS data                 │
   │  ├── locals_sns.tf    # SNS data                 │
   │  └── outputs.tf       # Output values            │
   └───────────────────────────────────────────────────┘
                     │
                     │ uses modules
                     │
   ┌─────────────────▼─────────────────────────────────┐
   │  scripts/terraform/modules/                       │
   │  ├── lambda/      # Reusable Lambda module       │
   │  ├── glue/        # Reusable Glue module         │
   │  ├── sqs/         # Reusable SQS module          │
   │  └── sns/         # Reusable SNS module          │
   └───────────────────────────────────────────────────┘

┌─────────────────────────────────────────────────────────────────────────┐
│                         PHASE 3: DEPLOYMENT                              │
└─────────────────────────────────────────────────────────────────────────┘

   ┌──────────────────────────────────────┐
   │  Manual Review & Customization       │
   │  ┌────────────────────────────────┐  │
   │  │ Update variables.tf            │  │
   │  │  - IAM role ARNs               │  │
   │  │  - VPC subnet/security groups  │  │
   │  │  - KMS key IDs                 │  │
   │  │  - S3 script locations         │  │
   │  └────────────────────────────────┘  │
   └─────────────────┬────────────────────┘
                     │
                     │
   ┌─────────────────▼────────────────────┐
   │  Terraform Workflow                  │
   │  ┌────────────────────────────────┐  │
   │  │ terraform init                 │  │
   │  │  - Initialize providers        │  │
   │  │  - Download modules            │  │
   │  └────────────────────────────────┘  │
   │  ┌────────────────────────────────┐  │
   │  │ terraform validate             │  │
   │  │  - Validate syntax             │  │
   │  └────────────────────────────────┘  │
   │  ┌────────────────────────────────┐  │
   │  │ terraform plan                 │  │
   │  │  - Preview changes             │  │
   │  │  - Check for errors            │  │
   │  └────────────────────────────────┘  │
   │  ┌────────────────────────────────┐  │
   │  │ terraform apply                │  │
   │  │  - Create resources            │  │
   │  │  - Output ARNs                 │  │
   │  └────────────────────────────────┘  │
   └─────────────────┬────────────────────┘
                     │
                     │ AWS API calls
                     │
   ┌─────────────────▼────────────────────┐
   │  Target AWS Account                  │
   │  ┌────────────────────────────────┐  │
   │  │  ✓ Lambda Functions            │  │
   │  │  ✓ Glue Jobs & Databases       │  │
   │  │  ✓ SQS Queues                  │  │
   │  │  ✓ SNS Topics                  │  │
   │  └────────────────────────────────┘  │
   └──────────────────────────────────────┘
```

## Orchestration with migrate.sh

```
┌─────────────────────────────────────────────────────────────────┐
│                        ./migrate.sh                             │
└─────────────────────────────────────────────────────────────────┘

    ┌──────────────┐
    │  Command     │
    └──────┬───────┘
           │
           ├────────┐
           │        │
    ┌──────▼─────┐  │  Individual Commands
    │  extract   │  │
    └──────┬─────┘  │  ./migrate.sh extract
           │        │  ./migrate.sh generate
    ┌──────▼─────┐  │  ./migrate.sh plan
    │  generate  │  │  ./migrate.sh apply
    └──────┬─────┘  │
           │        │
    ┌──────▼─────┐  │
    │    plan    │  │
    └──────┬─────┘  │
           │        │
    ┌──────▼─────┐  │
    │   apply    │◄─┘
    └────────────┘

           OR

    ┌──────────────┐
    │     all      │  Complete Workflow
    └──────┬───────┘
           │          ./migrate.sh all
           │
    ┌──────▼───────────────────────────┐
    │  1. Pre-flight checks            │
    │     - Verify dependencies        │
    │     - Check AWS credentials      │
    │     - Validate config            │
    └──────┬───────────────────────────┘
           │
    ┌──────▼───────────────────────────┐
    │  2. Extract resources            │
    │     - Run extract_all.sh         │
    │     - Save to output/source/     │
    └──────┬───────────────────────────┘
           │
    ┌──────▼───────────────────────────┐
    │  3. Generate Terraform           │
    │     - Run generate_terraform.sh  │
    │     - Create TF configs          │
    └──────┬───────────────────────────┘
           │
    ┌──────▼───────────────────────────┐
    │  4. Plan changes                 │
    │     - terraform init             │
    │     - terraform validate         │
    │     - terraform plan             │
    └──────┬───────────────────────────┘
           │
    ┌──────▼───────────────────────────┐
    │  5. Apply (if not dry-run)       │
    │     - Confirm with user          │
    │     - terraform apply            │
    │     - Output success             │
    └──────────────────────────────────┘
```

## Resource Dependencies

```
┌─────────────────────────────────────────────────────────────────┐
│                    Resource Relationships                        │
└─────────────────────────────────────────────────────────────────┘

     ┌──────────────┐
     │  SNS Topic   │
     └──────┬───────┘
            │
            │ subscription
            │
     ┌──────▼───────┐        ┌─────────────────┐
     │  SQS Queue   │───────▶│  SQS DLQ        │
     └──────┬───────┘  DLQ   └─────────────────┘
            │
            │ event source
            │
     ┌──────▼───────────┐
     │  Lambda Function │
     └──────┬───────────┘
            │
            │ trigger
            │
     ┌──────▼───────────┐
     │   Glue Job       │
     │  (via EventBridge)│
     └──────────────────┘


  Deployment Order (handled by Terraform):
  ─────────────────────────────────────────
  1. SNS Topics (no dependencies)
  2. SQS DLQs (no dependencies)
  3. SQS Queues (may depend on DLQ)
  4. Lambda Functions (may depend on SQS/DLQ)
  5. SNS Subscriptions (depend on topics and queues)
  6. Glue Databases (no dependencies)
  7. Glue Tables (depend on databases)
  8. Glue Jobs (depend on databases)
  9. Glue Crawlers (depend on databases)
  10. Glue Triggers (depend on jobs/crawlers)
```

## File Processing Flow

```
┌─────────────────────────────────────────────────────────────────┐
│              Lambda Function Migration Example                   │
└─────────────────────────────────────────────────────────────────┘

Source Account
     │
     │ extract_lambda.py
     │
     ▼
  my-function.json
  {
    "FunctionName": "my-function",
    "Runtime": "python3.9",
    "Handler": "index.handler",
    "MemorySize": 256,
    "Timeout": 30,
    "Environment": {
      "Variables": {
        "DB_HOST": "source-db.amazonaws.com"
      }
    },
    "VpcConfig": {
      "SubnetIds": ["subnet-123"],
      "SecurityGroupIds": ["sg-456"]
    }
  }
     │
     │ generate_terraform.sh
     │
     ▼
  locals_lambda.tf
  locals {
    lambda_functions = {
      "my-function" = {
        function_name = "my-function"
        runtime = "python3.9"
        handler = "index.handler"
        memory_size = 256
        timeout = 30
        environment_variables = {
          DB_HOST = "source-db.amazonaws.com"  # ⚠️ REVIEW
        }
        vpc_config = {
          subnet_ids = ["subnet-123"]  # ⚠️ UPDATE
          security_group_ids = ["sg-456"]  # ⚠️ UPDATE
        }
      }
    }
  }
     │
     │ MANUAL REVIEW & UPDATE
     │
     ▼
  Updated locals_lambda.tf
  locals {
    lambda_functions = {
      "my-function" = {
        # ... same config ...
        environment_variables = {
          DB_HOST = "target-db.amazonaws.com"  # ✓ Updated
        }
        vpc_config = {
          subnet_ids = ["subnet-789"]  # ✓ Updated
          security_group_ids = ["sg-012"]  # ✓ Updated
        }
      }
    }
  }
     │
     │ terraform apply
     │
     ▼
Target Account
  ✓ Lambda Function Created
```

## Error Handling Flow

```
┌─────────────────────────────────────────────────────────────────┐
│                      Error Handling                              │
└─────────────────────────────────────────────────────────────────┘

  Start
    │
    ▼
  ┌──────────────────┐
  │ Pre-flight Check │
  └────────┬─────────┘
           │
      ┌────▼─────┐
      │ Success? │
      └────┬─────┘
           │
    ┌──────┴──────┐
    │             │
   NO            YES
    │             │
    ▼             ▼
  Error        Continue
    │
    ├─ Missing dependency → Install guide
    ├─ AWS auth failed → Check credentials
    ├─ Config invalid → Fix config.json
    └─ Exit

  Continue
    │
    ▼
  ┌──────────────────┐
  │    Extraction    │
  └────────┬─────────┘
           │
      ┌────▼─────┐
      │ Success? │
      └────┬─────┘
           │
    ┌──────┴──────┐
    │             │
   NO            YES
    │             │
    ▼             ▼
  Error        Continue
    │
    ├─ Permission denied → Check IAM
    ├─ Resource not found → Check name
    ├─ Network error → Check connectivity
    └─ Exit

  ... (similar for each phase) ...
```

## Command Reference

```
┌─────────────────────────────────────────────────────────────────┐
│                    Quick Command Reference                       │
└─────────────────────────────────────────────────────────────────┘

Setup & Configuration
───────────────────────────────────────────────────────────────────
  ./setup.sh                          # Initial setup
  vim config/config.json              # Edit configuration

Extraction (Individual)
───────────────────────────────────────────────────────────────────
  python3 extract_lambda.py <profile> <region> <output>
  python3 extract_glue.py <profile> <region> <output>
  python3 extract_sqs.py <profile> <region> <output>
  python3 extract_sns.py <profile> <region> <output>

Extraction (All)
───────────────────────────────────────────────────────────────────
  ./extract_all.sh                    # Extract all resources

Migration (Complete)
───────────────────────────────────────────────────────────────────
  ./migrate.sh all                    # Full workflow
  ./migrate.sh all --dry-run          # Dry run mode

Migration (Step-by-Step)
───────────────────────────────────────────────────────────────────
  ./migrate.sh extract                # Step 1: Extract
  ./migrate.sh generate               # Step 2: Generate TF
  ./migrate.sh plan                   # Step 3: Plan
  ./migrate.sh apply                  # Step 4: Apply
  ./migrate.sh apply --yes            # Apply without prompt

Terraform (Manual)
───────────────────────────────────────────────────────────────────
  cd scripts/terraform/environments/target
  terraform init                      # Initialize
  terraform validate                  # Validate
  terraform plan                      # Plan
  terraform apply                     # Apply
  terraform destroy                   # Destroy (cleanup)
```

This visual workflow should help you understand how all the components work together!
