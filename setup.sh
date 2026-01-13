#!/bin/bash

# Setup script for AWS Migration Toolkit
# This script prepares the environment for migration

set -e

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

echo "================================================"
echo "  AWS Migration Toolkit - Setup"
echo "================================================"
echo ""

# Make bash scripts executable
echo -e "${GREEN}Making bash scripts executable...${NC}"
chmod +x scripts/bash/*.sh
chmod +x setup.sh

# Check for required commands
echo -e "${GREEN}Checking dependencies...${NC}"

check_command() {
    if command -v $1 &> /dev/null; then
        echo "  ✓ $1 found"
    else
        echo "  ✗ $1 NOT found - please install $1"
        return 1
    fi
}

MISSING=0

check_command python3 || MISSING=1
check_command terraform || MISSING=1
check_command aws || MISSING=1
check_command jq || MISSING=1

# Check Python packages
echo -e "${GREEN}Checking Python packages...${NC}"
python3 -c "import boto3" 2>/dev/null && echo "  ✓ boto3 installed" || {
    echo "  ✗ boto3 NOT installed"
    echo "    Install with: pip install -r requirements.txt"
    MISSING=1
}

python3 -c "import requests" 2>/dev/null && echo "  ✓ requests installed" || {
    echo "  ✗ requests NOT installed"
    echo "    Install with: pip install -r requirements.txt"
    MISSING=1
}

echo ""

if [ $MISSING -eq 1 ]; then
    echo -e "${YELLOW}Some dependencies are missing. Please install them before proceeding.${NC}"
    echo ""
    echo "Installation instructions:"
    echo "  - Python 3: https://www.python.org/downloads/"
    echo "  - Terraform: https://www.terraform.io/downloads"
    echo "  - AWS CLI: https://aws.amazon.com/cli/"
    echo "  - jq: https://stedolan.github.io/jq/download/"
    echo "  - Python packages: pip install -r requirements.txt"
    exit 1
fi

# Create necessary directories
echo -e "${GREEN}Creating directory structure...${NC}"
mkdir -p output/source
mkdir -p output/terraform
mkdir -p scripts/terraform/environments/target

# Check AWS credentials
echo -e "${GREEN}Checking AWS configuration...${NC}"

if [ -f "$HOME/.aws/credentials" ] || [ -f "$HOME/.aws/config" ]; then
    echo "  ✓ AWS credentials file found"
else
    echo -e "${YELLOW}  ! AWS credentials not configured${NC}"
    echo "    Run: aws configure --profile source-account"
    echo "    Run: aws configure --profile target-account"
fi

echo ""
echo "================================================"
echo -e "${GREEN}Setup complete!${NC}"
echo "================================================"
echo ""
echo "Next steps:"
echo "  1. Edit config/config.json with your AWS account details"
echo "  2. Run: cd scripts/bash && ./migrate.sh extract"
echo "  3. See QUICK_START.md for detailed instructions"
echo ""
