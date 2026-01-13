#!/bin/bash

# Extract all AWS resources from source account
# Usage: ./extract_all.sh

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$(dirname "$SCRIPT_DIR")")"
CONFIG_FILE="${PROJECT_ROOT}/config/config.json"
PYTHON_SCRIPTS="${PROJECT_ROOT}/scripts/python"
OUTPUT_DIR="${PROJECT_ROOT}/output/source"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Function to print colored output
print_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Function to check if jq is installed
check_dependencies() {
    print_info "Checking dependencies..."

    if ! command -v jq &> /dev/null; then
        print_error "jq is not installed. Please install jq to continue."
        exit 1
    fi

    if ! command -v python3 &> /dev/null; then
        print_error "python3 is not installed. Please install python3 to continue."
        exit 1
    fi

    # Check for required Python packages
    python3 -c "import boto3" 2>/dev/null || {
        print_error "boto3 is not installed. Please run: pip install boto3"
        exit 1
    }

    python3 -c "import requests" 2>/dev/null || {
        print_error "requests is not installed. Please run: pip install requests"
        exit 1
    }

    print_info "All dependencies satisfied."
}

# Function to read config
read_config() {
    if [ ! -f "$CONFIG_FILE" ]; then
        print_error "Config file not found: $CONFIG_FILE"
        exit 1
    fi

    PROFILE=$(jq -r '.source_account.profile' "$CONFIG_FILE")
    REGION=$(jq -r '.source_account.region' "$CONFIG_FILE")

    print_info "Using profile: $PROFILE"
    print_info "Using region: $REGION"
}

# Function to extract Lambda functions
extract_lambda() {
    if [ "$(jq -r '.resources.lambda.enabled' "$CONFIG_FILE")" == "true" ]; then
        print_info "Extracting Lambda functions..."

        FUNCTION_NAMES=$(jq -r '.resources.lambda.function_names[]' "$CONFIG_FILE" 2>/dev/null || echo "")

        if [ -z "$FUNCTION_NAMES" ]; then
            python3 "${PYTHON_SCRIPTS}/extract_lambda.py" "$PROFILE" "$REGION" "$OUTPUT_DIR"
        else
            python3 "${PYTHON_SCRIPTS}/extract_lambda.py" "$PROFILE" "$REGION" "$OUTPUT_DIR" $FUNCTION_NAMES
        fi

        print_info "Lambda extraction complete."
    else
        print_warning "Lambda extraction is disabled in config."
    fi
}

# Function to extract Glue resources
extract_glue() {
    if [ "$(jq -r '.resources.glue.enabled' "$CONFIG_FILE")" == "true" ]; then
        print_info "Extracting Glue resources..."

        JOB_NAMES=$(jq -r '.resources.glue.job_names[]' "$CONFIG_FILE" 2>/dev/null || echo "")
        DB_NAMES=$(jq -r '.resources.glue.database_names[]' "$CONFIG_FILE" 2>/dev/null || echo "")

        CMD="${PYTHON_SCRIPTS}/extract_glue.py $PROFILE $REGION $OUTPUT_DIR"

        if [ -n "$JOB_NAMES" ]; then
            CMD="$CMD $JOB_NAMES"
        fi

        if [ -n "$DB_NAMES" ]; then
            CMD="$CMD --databases $DB_NAMES"
        fi

        python3 $CMD

        print_info "Glue extraction complete."
    else
        print_warning "Glue extraction is disabled in config."
    fi
}

# Function to extract SQS queues
extract_sqs() {
    if [ "$(jq -r '.resources.sqs.enabled' "$CONFIG_FILE")" == "true" ]; then
        print_info "Extracting SQS queues..."

        QUEUE_NAMES=$(jq -r '.resources.sqs.queue_names[]' "$CONFIG_FILE" 2>/dev/null || echo "")

        if [ -z "$QUEUE_NAMES" ]; then
            python3 "${PYTHON_SCRIPTS}/extract_sqs.py" "$PROFILE" "$REGION" "$OUTPUT_DIR"
        else
            python3 "${PYTHON_SCRIPTS}/extract_sqs.py" "$PROFILE" "$REGION" "$OUTPUT_DIR" $QUEUE_NAMES
        fi

        print_info "SQS extraction complete."
    else
        print_warning "SQS extraction is disabled in config."
    fi
}

# Function to extract SNS topics
extract_sns() {
    if [ "$(jq -r '.resources.sns.enabled' "$CONFIG_FILE")" == "true" ]; then
        print_info "Extracting SNS topics..."

        TOPIC_NAMES=$(jq -r '.resources.sns.topic_names[]' "$CONFIG_FILE" 2>/dev/null || echo "")

        if [ -z "$TOPIC_NAMES" ]; then
            python3 "${PYTHON_SCRIPTS}/extract_sns.py" "$PROFILE" "$REGION" "$OUTPUT_DIR"
        else
            python3 "${PYTHON_SCRIPTS}/extract_sns.py" "$PROFILE" "$REGION" "$OUTPUT_DIR" $TOPIC_NAMES
        fi

        print_info "SNS extraction complete."
    else
        print_warning "SNS extraction is disabled in config."
    fi
}

# Function to create extraction summary
create_summary() {
    print_info "Creating extraction summary..."

    SUMMARY_FILE="${OUTPUT_DIR}/extraction_summary.json"

    cat > "$SUMMARY_FILE" <<EOF
{
    "extraction_date": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
    "source_profile": "$PROFILE",
    "source_region": "$REGION",
    "resources": {
        "lambda": {
            "enabled": $(jq -r '.resources.lambda.enabled' "$CONFIG_FILE"),
            "count": $(find "${OUTPUT_DIR}/lambda/configs" -name "*.json" 2>/dev/null | wc -l || echo 0)
        },
        "glue": {
            "enabled": $(jq -r '.resources.glue.enabled' "$CONFIG_FILE"),
            "jobs_count": $(find "${OUTPUT_DIR}/glue/jobs" -name "*.json" 2>/dev/null | wc -l || echo 0),
            "databases_count": $(find "${OUTPUT_DIR}/glue/databases" -name "*.json" 2>/dev/null | wc -l || echo 0)
        },
        "sqs": {
            "enabled": $(jq -r '.resources.sqs.enabled' "$CONFIG_FILE"),
            "count": $(find "${OUTPUT_DIR}/sqs/queues" -name "*.json" 2>/dev/null | wc -l || echo 0)
        },
        "sns": {
            "enabled": $(jq -r '.resources.sns.enabled' "$CONFIG_FILE"),
            "count": $(find "${OUTPUT_DIR}/sns/topics" -name "*.json" 2>/dev/null | wc -l || echo 0)
        }
    }
}
EOF

    print_info "Summary saved to: $SUMMARY_FILE"
    cat "$SUMMARY_FILE"
}

# Main execution
main() {
    print_info "Starting AWS resource extraction..."
    print_info "Project root: $PROJECT_ROOT"
    print_info "Output directory: $OUTPUT_DIR"

    check_dependencies
    read_config

    # Create output directory
    mkdir -p "$OUTPUT_DIR"

    # Extract resources
    extract_lambda
    extract_glue
    extract_sqs
    extract_sns

    # Create summary
    create_summary

    print_info "Extraction complete! Output saved to: $OUTPUT_DIR"
}

# Run main function
main "$@"
