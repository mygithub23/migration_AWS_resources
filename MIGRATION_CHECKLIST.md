# AWS Resource Migration Checklist

Use this checklist to ensure a smooth migration process.

## Pre-Migration Checklist

### Environment Setup
- [ ] Python 3.8+ installed and verified (`python3 --version`)
- [ ] Terraform 1.0+ installed and verified (`terraform --version`)
- [ ] AWS CLI v2 installed and verified (`aws --version`)
- [ ] jq installed and verified (`jq --version`)
- [ ] Python dependencies installed (`pip install -r requirements.txt`)
- [ ] Git installed (optional, for version control)

### AWS Account Setup

#### Source Account
- [ ] AWS CLI profile configured (`aws configure --profile source-account`)
- [ ] Credentials tested (`aws sts get-caller-identity --profile source-account`)
- [ ] Read permissions verified for:
  - [ ] Lambda (GetFunction, ListFunctions, GetPolicy)
  - [ ] Glue (GetJob, GetDatabase, GetTable, GetCrawler)
  - [ ] SQS (ListQueues, GetQueueAttributes)
  - [ ] SNS (ListTopics, GetTopicAttributes, ListSubscriptions)
  - [ ] S3 (GetObject for Lambda code and Glue scripts)

#### Target Account
- [ ] AWS CLI profile configured (`aws configure --profile target-account`)
- [ ] Credentials tested (`aws sts get-caller-identity --profile target-account`)
- [ ] Write permissions verified for all services
- [ ] IAM roles created:
  - [ ] Lambda execution role
  - [ ] Glue service role
- [ ] VPC resources identified (subnets, security groups)
- [ ] KMS keys created or identified (if using encryption)
- [ ] S3 bucket created for Glue scripts and Lambda artifacts

### Configuration
- [ ] `config/config.json` updated with:
  - [ ] Source account profile, region, and account ID
  - [ ] Target account profile, region, and account ID
  - [ ] S3 bucket names for artifacts
  - [ ] Resource filters (if selective migration)
  - [ ] Migration tags
- [ ] Dry-run mode enabled (`"dry_run": true`)
- [ ] Backup enabled (`"backup_enabled": true`)

## Migration Execution Checklist

### Phase 1: Extraction
- [ ] Run setup script (`./setup.sh`)
- [ ] Navigate to bash scripts directory (`cd scripts/bash`)
- [ ] Execute extraction (`./migrate.sh extract`)
- [ ] Verify output in `output/source/`:
  - [ ] Lambda functions extracted
  - [ ] Glue jobs and databases extracted
  - [ ] SQS queues extracted
  - [ ] SNS topics extracted
- [ ] Review extraction summary (`output/source/extraction_summary.json`)
- [ ] Check for any error messages in console output
- [ ] Backup extracted data (`cp -r output/source output/source.backup`)

### Phase 2: Terraform Generation
- [ ] Execute generation (`./migrate.sh generate`)
- [ ] Verify Terraform files created in `scripts/terraform/environments/target/`
- [ ] Review generated README (`scripts/terraform/environments/target/README.md`)
- [ ] Check for any warnings or errors

### Phase 3: Configuration Review (CRITICAL)

#### Review and Update Variables
- [ ] Open `scripts/terraform/environments/target/variables.tf`
- [ ] Update `lambda_role_arn` with target account IAM role ARN
- [ ] Update `glue_role_arn` with target account IAM role ARN
- [ ] Verify region and account ID
- [ ] Review and update default tags

#### Review Lambda Configuration
- [ ] Open `scripts/terraform/environments/target/locals_lambda.tf`
- [ ] For each function:
  - [ ] Review environment variables for hardcoded values
  - [ ] Update environment variables with target account values
  - [ ] Update VPC subnet IDs (if applicable)
  - [ ] Update VPC security group IDs (if applicable)
  - [ ] Update KMS key IDs (if using encryption)
  - [ ] Verify Lambda layer ARNs are available in target account
  - [ ] Check event source mapping ARNs
  - [ ] Update DLQ ARNs (if applicable)

#### Review Glue Configuration
- [ ] Open generated Glue Terraform files
- [ ] For each job:
  - [ ] Upload Glue scripts to target S3 bucket
  - [ ] Update script_location with target S3 path
  - [ ] Review and update default arguments
  - [ ] Update connection credentials (mask in config)
  - [ ] Verify database and table configurations
  - [ ] Update crawler S3 paths
  - [ ] Review trigger schedules

#### Review SQS Configuration
- [ ] Open `scripts/terraform/environments/target/locals_sqs.tf`
- [ ] For each queue:
  - [ ] Verify queue names don't conflict
  - [ ] Update KMS key IDs (if using encryption)
  - [ ] Review DLQ configurations
  - [ ] Verify FIFO settings
  - [ ] Check message retention periods

#### Review SNS Configuration
- [ ] Open `scripts/terraform/environments/target/locals_sns.tf`
- [ ] For each topic:
  - [ ] Verify topic names don't conflict
  - [ ] Update KMS key IDs (if using encryption)
  - [ ] Review subscription endpoints
  - [ ] Update subscription ARNs for SQS/Lambda
  - [ ] Note: Email subscriptions will need re-confirmation
  - [ ] Review filter policies

#### Security Review
- [ ] No hardcoded credentials in any file
- [ ] Sensitive values moved to AWS Secrets Manager or Parameter Store
- [ ] KMS encryption enabled where required
- [ ] VPC configurations reviewed
- [ ] IAM policies follow least privilege
- [ ] Resource policies reviewed

### Phase 4: Planning
- [ ] Execute Terraform plan (`./migrate.sh plan`)
- [ ] Review plan output:
  - [ ] Number of resources to be created matches expectations
  - [ ] No unexpected changes or deletions
  - [ ] Resource names are correct
  - [ ] All ARN references are valid
  - [ ] Dependencies are resolved correctly
- [ ] Save plan output for documentation
- [ ] Address any errors or warnings
- [ ] Run `terraform validate` to check syntax

### Phase 5: Apply (Deployment)

#### Pre-Apply
- [ ] All previous checklist items completed
- [ ] Team notified of upcoming migration
- [ ] Maintenance window scheduled (if applicable)
- [ ] Rollback plan prepared
- [ ] Monitoring dashboards ready

#### Disable Dry-Run
- [ ] Update `config/config.json`: set `"dry_run": false`
- [ ] Re-run plan to verify (`./migrate.sh plan`)

#### Execute Apply
- [ ] Execute apply (`./migrate.sh apply`)
- [ ] Review changes one final time when prompted
- [ ] Type "yes" to confirm
- [ ] Monitor apply progress
- [ ] Note any warnings or errors
- [ ] Save apply output/logs

#### Verify Deployment
- [ ] Check Terraform outputs
- [ ] Verify all resources created in AWS Console
- [ ] Check CloudFormation stacks (if applicable)

## Post-Migration Checklist

### Resource Verification

#### Lambda Functions
- [ ] List all functions (`aws lambda list-functions --profile target-account`)
- [ ] For each function:
  - [ ] Function exists and is active
  - [ ] Configuration matches expected values
  - [ ] Environment variables are correct
  - [ ] VPC configuration is correct
  - [ ] Layers are attached
  - [ ] Triggers are configured
  - [ ] CloudWatch log group exists
  - [ ] IAM role is attached
  - [ ] Test with sample event
  - [ ] Check logs for errors

#### Glue Jobs
- [ ] List all jobs (`aws glue get-jobs --profile target-account`)
- [ ] For each job:
  - [ ] Job exists and is enabled
  - [ ] Script location is accessible
  - [ ] Configuration matches expected values
  - [ ] Database and table exist
  - [ ] Connections work
  - [ ] Run test job execution
  - [ ] Check CloudWatch logs
  - [ ] Verify output data

#### SQS Queues
- [ ] List all queues (`aws sqs list-queues --profile target-account`)
- [ ] For each queue:
  - [ ] Queue exists and is active
  - [ ] DLQ is configured (if applicable)
  - [ ] Encryption is enabled (if required)
  - [ ] Send test message
  - [ ] Receive test message
  - [ ] Verify message attributes
  - [ ] Check monitoring metrics

#### SNS Topics
- [ ] List all topics (`aws sns list-topics --profile target-account`)
- [ ] For each topic:
  - [ ] Topic exists and is active
  - [ ] Subscriptions are created
  - [ ] Email subscriptions confirmed
  - [ ] Encryption is enabled (if required)
  - [ ] Publish test message
  - [ ] Verify message delivery
  - [ ] Check subscription filters

### Integration Testing
- [ ] End-to-end workflow tests
- [ ] Lambda → SQS integration
- [ ] SNS → SQS integration
- [ ] SNS → Lambda integration
- [ ] SQS → Lambda trigger
- [ ] Glue job → Database writes
- [ ] Error handling and DLQ flows
- [ ] Cross-service communication

### Monitoring Setup
- [ ] CloudWatch alarms configured for:
  - [ ] Lambda errors and throttles
  - [ ] Glue job failures
  - [ ] SQS queue depth
  - [ ] SNS delivery failures
- [ ] CloudWatch dashboards created
- [ ] Log groups retention configured
- [ ] X-Ray tracing enabled (if required)
- [ ] SNS notifications for alarms

### Security Verification
- [ ] IAM roles and policies reviewed
- [ ] Resource-based policies verified
- [ ] Encryption at rest verified
- [ ] Encryption in transit verified
- [ ] VPC configurations validated
- [ ] Security group rules reviewed
- [ ] KMS key permissions verified
- [ ] CloudTrail logging enabled

### Configuration Updates

#### Application Updates
- [ ] Update application configs with new ARNs
- [ ] Update environment variables
- [ ] Update connection strings
- [ ] Update API endpoints
- [ ] Update DNS records (if applicable)

#### Secrets Management
- [ ] Create secrets in AWS Secrets Manager
- [ ] Update Lambda environment variables to reference secrets
- [ ] Update Glue connections with new credentials
- [ ] Rotate credentials if needed

#### SNS Email Subscriptions
- [ ] Confirm all email subscriptions
- [ ] Update email addresses if needed
- [ ] Test email delivery

### Documentation
- [ ] Document all manual changes made
- [ ] Update architecture diagrams
- [ ] Document new ARNs and endpoints
- [ ] Create runbook for operations
- [ ] Update team wiki/documentation
- [ ] Document known issues or limitations

### Performance Testing
- [ ] Load test Lambda functions
- [ ] Run Glue jobs with production data size
- [ ] Test SQS throughput
- [ ] Test SNS fan-out performance
- [ ] Monitor CloudWatch metrics
- [ ] Optimize as needed

### Cleanup
- [ ] Remove test messages from queues
- [ ] Delete test Lambda invocations logs (if needed)
- [ ] Clean up test data
- [ ] Archive migration artifacts
- [ ] Commit Terraform code to version control

## Rollback Checklist (If Needed)

### Preparation
- [ ] Have extraction backup available
- [ ] Document state before rollback
- [ ] Notify team of rollback

### Execution
- [ ] Navigate to Terraform directory
- [ ] Run `terraform destroy`
- [ ] Confirm destruction
- [ ] Verify all resources deleted
- [ ] Check for any orphaned resources

### Verification
- [ ] Confirm all resources removed
- [ ] Check for remaining CloudWatch logs
- [ ] Verify no billing impact
- [ ] Update documentation

## Long-Term Maintenance Checklist

### Week 1
- [ ] Daily monitoring of all services
- [ ] Check CloudWatch alarms
- [ ] Review logs for errors
- [ ] Monitor costs
- [ ] Address any issues immediately

### Week 2-4
- [ ] Regular monitoring
- [ ] Performance optimization
- [ ] Cost optimization
- [ ] Update documentation as needed

### Monthly
- [ ] Review and update IAM permissions
- [ ] Rotate credentials
- [ ] Review CloudWatch metrics
- [ ] Optimize resource configurations
- [ ] Update Terraform code for any manual changes

### Quarterly
- [ ] Security audit
- [ ] Cost review and optimization
- [ ] Update dependencies (Lambda runtimes, Glue versions)
- [ ] Review disaster recovery procedures

## Success Criteria

Migration is considered successful when:
- [ ] All resources deployed without errors
- [ ] All integration tests passing
- [ ] Monitoring and alarms configured
- [ ] No critical issues in logs
- [ ] Performance meets or exceeds source account
- [ ] Team trained on new environment
- [ ] Documentation complete and accurate
- [ ] Stakeholders notified and satisfied

## Common Issues Checklist

If you encounter issues, check:
- [ ] IAM permissions are correct
- [ ] VPC configurations are accurate
- [ ] KMS keys are accessible
- [ ] S3 paths are correct
- [ ] ARNs are updated for target account
- [ ] Security groups allow required traffic
- [ ] Subnet routing is configured
- [ ] Environment variables are correct
- [ ] Dependencies are met
- [ ] Resource limits not exceeded

## Emergency Contacts

Document your emergency contacts:
- AWS Support: ___________________________
- Team Lead: ______________________________
- DevOps Engineer: ________________________
- Security Team: __________________________

---

**Note**: Keep this checklist handy during migration. Check off items as you complete them. If you need to pause and resume later, this will help track progress.
