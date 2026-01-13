#!/usr/bin/env python3
"""
Extract AWS Lambda function configurations and code from source account.
"""

import boto3
import json
import os
import sys
import requests
from pathlib import Path
from typing import Dict, List, Any
import base64


class LambdaExtractor:
    def __init__(self, profile: str, region: str, output_dir: str):
        """Initialize Lambda extractor with AWS session."""
        self.session = boto3.Session(profile_name=profile, region_name=region)
        self.lambda_client = self.session.client('lambda')
        self.iam_client = self.session.client('iam')
        self.output_dir = Path(output_dir)
        self.output_dir.mkdir(parents=True, exist_ok=True)

    def list_all_functions(self) -> List[str]:
        """List all Lambda functions in the account."""
        functions = []
        paginator = self.lambda_client.get_paginator('list_functions')

        for page in paginator.paginate():
            for func in page['Functions']:
                functions.append(func['FunctionName'])

        return functions

    def get_function_configuration(self, function_name: str) -> Dict[str, Any]:
        """Get detailed configuration for a Lambda function."""
        try:
            config = self.lambda_client.get_function_configuration(
                FunctionName=function_name
            )

            # Remove non-serializable and account-specific fields
            fields_to_remove = [
                'FunctionArn', 'LastModified', 'RevisionId',
                'MasterArn', 'CodeSha256', 'CodeSize', 'State',
                'StateReason', 'StateReasonCode', 'LastUpdateStatus',
                'LastUpdateStatusReason', 'LastUpdateStatusReasonCode',
                'ResponseMetadata', 'SigningProfileVersionArn', 'SigningJobArn'
            ]

            for field in fields_to_remove:
                config.pop(field, None)

            return config

        except Exception as e:
            print(f"Error getting configuration for {function_name}: {e}")
            return {}

    def download_function_code(self, function_name: str) -> str:
        """Download Lambda function deployment package."""
        try:
            response = self.lambda_client.get_function(FunctionName=function_name)
            code_location = response['Code']['Location']

            # Download the deployment package
            code_response = requests.get(code_location)

            if code_response.status_code == 200:
                code_dir = self.output_dir / 'lambda' / 'code'
                code_dir.mkdir(parents=True, exist_ok=True)

                zip_path = code_dir / f"{function_name}.zip"
                with open(zip_path, 'wb') as f:
                    f.write(code_response.content)

                return str(zip_path)
            else:
                print(f"Failed to download code for {function_name}")
                return ""

        except Exception as e:
            print(f"Error downloading code for {function_name}: {e}")
            return ""

    def get_function_layers(self, function_name: str) -> List[Dict[str, Any]]:
        """Get Lambda layers attached to function."""
        try:
            config = self.lambda_client.get_function_configuration(
                FunctionName=function_name
            )

            layers = []
            if 'Layers' in config:
                for layer in config['Layers']:
                    layer_info = {
                        'Arn': layer['Arn'],
                        'CodeSize': layer.get('CodeSize', 0)
                    }
                    layers.append(layer_info)

            return layers

        except Exception as e:
            print(f"Error getting layers for {function_name}: {e}")
            return []

    def get_event_source_mappings(self, function_name: str) -> List[Dict[str, Any]]:
        """Get event source mappings for Lambda function."""
        try:
            mappings = []
            paginator = self.lambda_client.get_paginator('list_event_source_mappings')

            for page in paginator.paginate(FunctionName=function_name):
                for mapping in page['EventSourceMappings']:
                    # Clean up account-specific fields
                    clean_mapping = {
                        'EventSourceArn': mapping.get('EventSourceArn', ''),
                        'BatchSize': mapping.get('BatchSize', 10),
                        'MaximumBatchingWindowInSeconds': mapping.get('MaximumBatchingWindowInSeconds', 0),
                        'Enabled': mapping.get('State', 'Enabled') == 'Enabled',
                        'StartingPosition': mapping.get('StartingPosition', 'LATEST'),
                        'MaximumRecordAgeInSeconds': mapping.get('MaximumRecordAgeInSeconds', -1),
                        'MaximumRetryAttempts': mapping.get('MaximumRetryAttempts', -1),
                        'ParallelizationFactor': mapping.get('ParallelizationFactor', 1),
                        'FunctionResponseTypes': mapping.get('FunctionResponseTypes', [])
                    }
                    mappings.append(clean_mapping)

            return mappings

        except Exception as e:
            print(f"Error getting event source mappings for {function_name}: {e}")
            return []

    def get_function_policy(self, function_name: str) -> Dict[str, Any]:
        """Get resource-based policy for Lambda function."""
        try:
            response = self.lambda_client.get_policy(FunctionName=function_name)
            policy = json.loads(response['Policy'])
            return policy
        except self.lambda_client.exceptions.ResourceNotFoundException:
            return {}
        except Exception as e:
            print(f"Error getting policy for {function_name}: {e}")
            return {}

    def extract_function(self, function_name: str) -> Dict[str, Any]:
        """Extract complete function configuration and code."""
        print(f"Extracting Lambda function: {function_name}")

        function_data = {
            'FunctionName': function_name,
            'Configuration': self.get_function_configuration(function_name),
            'Layers': self.get_function_layers(function_name),
            'EventSourceMappings': self.get_event_source_mappings(function_name),
            'Policy': self.get_function_policy(function_name),
            'CodePath': ''
        }

        # Download code
        code_path = self.download_function_code(function_name)
        function_data['CodePath'] = code_path

        return function_data

    def extract_all(self, function_names: List[str] = None) -> None:
        """Extract all or specified Lambda functions."""
        if not function_names:
            function_names = self.list_all_functions()

        print(f"Found {len(function_names)} Lambda function(s) to extract")

        all_functions = []

        for func_name in function_names:
            func_data = self.extract_function(func_name)
            all_functions.append(func_data)

            # Save individual function config
            func_output_dir = self.output_dir / 'lambda' / 'configs'
            func_output_dir.mkdir(parents=True, exist_ok=True)

            with open(func_output_dir / f"{func_name}.json", 'w') as f:
                json.dump(func_data, f, indent=2, default=str)

        # Save consolidated output
        output_file = self.output_dir / 'lambda' / 'all_functions.json'
        with open(output_file, 'w') as f:
            json.dump(all_functions, f, indent=2, default=str)

        print(f"Extraction complete. Output saved to: {output_file}")


def main():
    """Main execution function."""
    if len(sys.argv) < 4:
        print("Usage: python extract_lambda.py <profile> <region> <output_dir> [function_names...]")
        sys.exit(1)

    profile = sys.argv[1]
    region = sys.argv[2]
    output_dir = sys.argv[3]
    function_names = sys.argv[4:] if len(sys.argv) > 4 else None

    extractor = LambdaExtractor(profile, region, output_dir)
    extractor.extract_all(function_names)


if __name__ == "__main__":
    main()
