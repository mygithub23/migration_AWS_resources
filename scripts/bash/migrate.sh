#!/bin/bash

# End-to-end migration orchestration script
# Usage: ./migrate.sh [extract|generate|plan|apply|all]

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$(dirname "$SCRIPT_DIR")")"
CONFIG_FILE="${PROJECT_ROOT}/config/config.json"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

print_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

print_step() {
    echo -e "${BLUE}[STEP]${NC} $1"
}

# Show usage
show_usage() {
    cat <<EOF
AWS Resource Migration Tool

Usage: $0 [COMMAND] [OPTIONS]

Commands:
    extract     Extract resources from source account
    generate    Generate Terraform configuration from extracted data
    plan        Run terraform plan on generated configuration
    apply       Apply Terraform configuration to target account
    all         Run all steps (extract -> generate -> plan -> apply)
    help        Show this help message

Options:
    --dry-run   Perform dry run (for extract and apply steps)
    --yes       Auto-approve terraform apply (dangerous!)

Examples:
    $0 extract
    $0 generate
    $0 plan
    $0 apply
    $0 all --dry-run

Configuration:
    Edit config/config.json to customize:
    - Source and target AWS accounts
    - Resources to migrate
    - Migration options

EOF
}

# Check if config exists
check_config() {
    if [ ! -f "$CONFIG_FILE" ]; then
        print_error "Configuration file not found: $CONFIG_FILE"
        print_info "Please create and configure config/config.json"
        exit 1
    fi
}

# Extract resources from source account
run_extract() {
    print_step "STEP 1: Extracting resources from source account"

    if [ ! -f "${SCRIPT_DIR}/extract_all.sh" ]; then
        print_error "Extract script not found: ${SCRIPT_DIR}/extract_all.sh"
        exit 1
    fi

    bash "${SCRIPT_DIR}/extract_all.sh"

    print_info "Extraction completed successfully!"
}

# Generate Terraform configuration
run_generate() {
    print_step "STEP 2: Generating Terraform configuration"

    if [ ! -f "${SCRIPT_DIR}/generate_terraform.sh" ]; then
        print_error "Generate script not found: ${SCRIPT_DIR}/generate_terraform.sh"
        exit 1
    fi

    bash "${SCRIPT_DIR}/generate_terraform.sh"

    print_info "Terraform generation completed successfully!"
}

# Run terraform plan
run_plan() {
    print_step "STEP 3: Running Terraform plan"

    TERRAFORM_DIR="${PROJECT_ROOT}/scripts/terraform/environments/target"

    if [ ! -d "$TERRAFORM_DIR" ]; then
        print_error "Terraform directory not found: $TERRAFORM_DIR"
        print_warning "Run 'generate' command first"
        exit 1
    fi

    cd "$TERRAFORM_DIR"

    # Initialize if needed
    if [ ! -d ".terraform" ]; then
        print_info "Initializing Terraform..."
        terraform init
    fi

    # Validate
    print_info "Validating Terraform configuration..."
    terraform validate

    # Plan
    print_info "Creating Terraform plan..."
    terraform plan -out=tfplan

    print_info "Terraform plan completed successfully!"
    print_warning "Review the plan carefully before applying"
}

# Apply Terraform configuration
run_apply() {
    print_step "STEP 4: Applying Terraform configuration"

    TERRAFORM_DIR="${PROJECT_ROOT}/scripts/terraform/environments/target"

    if [ ! -d "$TERRAFORM_DIR" ]; then
        print_error "Terraform directory not found: $TERRAFORM_DIR"
        exit 1
    fi

    cd "$TERRAFORM_DIR"

    if [ ! -f "tfplan" ]; then
        print_error "Terraform plan not found. Run 'plan' command first"
        exit 1
    fi

    DRY_RUN=$(jq -r '.migration_options.dry_run' "$CONFIG_FILE")

    if [ "$DRY_RUN" == "true" ] && [ "$AUTO_APPROVE" != "true" ]; then
        print_warning "Dry run mode is enabled in config. Skipping apply."
        print_info "Set dry_run to false in config.json to enable apply"
        return
    fi

    if [ "$AUTO_APPROVE" == "true" ]; then
        print_warning "Auto-approve enabled. Applying without confirmation..."
        terraform apply tfplan
    else
        print_warning "This will create resources in the target account!"
        read -p "Are you sure you want to continue? (yes/no): " CONFIRM

        if [ "$CONFIRM" == "yes" ]; then
            terraform apply tfplan
        else
            print_info "Apply cancelled by user"
            exit 0
        fi
    fi

    print_info "Terraform apply completed successfully!"
    print_info "Migration complete!"
}

# Run all steps
run_all() {
    print_info "Running complete migration workflow..."

    run_extract
    run_generate
    run_plan

    DRY_RUN=$(jq -r '.migration_options.dry_run' "$CONFIG_FILE")

    if [ "$DRY_RUN" == "true" ]; then
        print_warning "Dry run mode enabled. Skipping apply step."
        print_info "Review the plan and set dry_run=false in config to apply changes"
    else
        run_apply
    fi
}

# Pre-flight checks
preflight_checks() {
    print_info "Running pre-flight checks..."

    # Check for required commands
    local required_commands=("jq" "python3" "aws" "terraform")

    for cmd in "${required_commands[@]}"; do
        if ! command -v "$cmd" &> /dev/null; then
            print_error "Required command not found: $cmd"
            exit 1
        fi
    done

    # Check Python packages
    python3 -c "import boto3" 2>/dev/null || {
        print_error "Python package 'boto3' not found. Install with: pip install boto3"
        exit 1
    }

    # Check AWS credentials
    SOURCE_PROFILE=$(jq -r '.source_account.profile' "$CONFIG_FILE")
    TARGET_PROFILE=$(jq -r '.target_account.profile' "$CONFIG_FILE")

    if ! aws sts get-caller-identity --profile "$SOURCE_PROFILE" &>/dev/null; then
        print_error "Cannot authenticate with source AWS profile: $SOURCE_PROFILE"
        exit 1
    fi

    if ! aws sts get-caller-identity --profile "$TARGET_PROFILE" &>/dev/null; then
        print_error "Cannot authenticate with target AWS profile: $TARGET_PROFILE"
        exit 1
    fi

    print_info "Pre-flight checks passed!"
}

# Parse command line arguments
AUTO_APPROVE=false
COMMAND=""

while [[ $# -gt 0 ]]; do
    case $1 in
        extract|generate|plan|apply|all|help)
            COMMAND=$1
            shift
            ;;
        --yes)
            AUTO_APPROVE=true
            shift
            ;;
        --dry-run)
            # Dry run is handled via config
            shift
            ;;
        *)
            print_error "Unknown option: $1"
            show_usage
            exit 1
            ;;
    esac
done

# Main execution
main() {
    echo "================================================"
    echo "    AWS Resource Migration Tool"
    echo "================================================"
    echo ""

    check_config

    if [ -z "$COMMAND" ] || [ "$COMMAND" == "help" ]; then
        show_usage
        exit 0
    fi

    preflight_checks

    case $COMMAND in
        extract)
            run_extract
            ;;
        generate)
            run_generate
            ;;
        plan)
            run_plan
            ;;
        apply)
            run_apply
            ;;
        all)
            run_all
            ;;
        *)
            print_error "Unknown command: $COMMAND"
            show_usage
            exit 1
            ;;
    esac

    echo ""
    echo "================================================"
    print_info "Done!"
    echo "================================================"
}

main "$@"
