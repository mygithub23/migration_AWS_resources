#!/usr/bin/env python3
"""
Extract AWS SQS queue configurations from source account.
"""

import boto3
import json
import sys
from pathlib import Path
from typing import Dict, List, Any


class SQSExtractor:
    def __init__(self, profile: str, region: str, output_dir: str):
        """Initialize SQS extractor with AWS session."""
        self.session = boto3.Session(profile_name=profile, region_name=region)
        self.sqs_client = self.session.client('sqs')
        self.output_dir = Path(output_dir)
        self.output_dir.mkdir(parents=True, exist_ok=True)

    def list_all_queues(self) -> List[str]:
        """List all SQS queue URLs in the account."""
        queues = []
        try:
            paginator = self.sqs_client.get_paginator('list_queues')

            for page in paginator.paginate():
                if 'QueueUrls' in page:
                    queues.extend(page['QueueUrls'])

        except Exception as e:
            print(f"Error listing queues: {e}")

        return queues

    def get_queue_name_from_url(self, queue_url: str) -> str:
        """Extract queue name from queue URL."""
        return queue_url.split('/')[-1]

    def get_queue_attributes(self, queue_url: str) -> Dict[str, Any]:
        """Get all attributes for an SQS queue."""
        try:
            response = self.sqs_client.get_queue_attributes(
                QueueUrl=queue_url,
                AttributeNames=['All']
            )

            attributes = response.get('Attributes', {})

            # Remove account-specific attributes
            fields_to_remove = [
                'QueueArn', 'CreatedTimestamp', 'LastModifiedTimestamp',
                'ApproximateNumberOfMessages', 'ApproximateNumberOfMessagesNotVisible',
                'ApproximateNumberOfMessagesDelayed'
            ]

            for field in fields_to_remove:
                attributes.pop(field, None)

            # Parse policy if present
            if 'Policy' in attributes:
                try:
                    attributes['Policy'] = json.loads(attributes['Policy'])
                except:
                    pass

            # Parse redrive policy if present
            if 'RedrivePolicy' in attributes:
                try:
                    attributes['RedrivePolicy'] = json.loads(attributes['RedrivePolicy'])
                except:
                    pass

            # Parse redrive allow policy if present
            if 'RedriveAllowPolicy' in attributes:
                try:
                    attributes['RedriveAllowPolicy'] = json.loads(attributes['RedriveAllowPolicy'])
                except:
                    pass

            return attributes

        except Exception as e:
            print(f"Error getting attributes for queue {queue_url}: {e}")
            return {}

    def get_queue_tags(self, queue_url: str) -> Dict[str, str]:
        """Get tags for an SQS queue."""
        try:
            response = self.sqs_client.list_queue_tags(QueueUrl=queue_url)
            return response.get('Tags', {})
        except Exception as e:
            print(f"Error getting tags for queue {queue_url}: {e}")
            return {}

    def extract_queue(self, queue_url: str) -> Dict[str, Any]:
        """Extract complete SQS queue configuration."""
        queue_name = self.get_queue_name_from_url(queue_url)
        print(f"Extracting SQS queue: {queue_name}")

        queue_data = {
            'QueueName': queue_name,
            'QueueUrl': queue_url,
            'Attributes': self.get_queue_attributes(queue_url),
            'Tags': self.get_queue_tags(queue_url)
        }

        # Determine if this is a FIFO queue
        queue_data['IsFifo'] = queue_name.endswith('.fifo')

        # Determine if this is a dead-letter queue
        queue_data['IsDeadLetterQueue'] = False
        if 'RedriveAllowPolicy' in queue_data['Attributes']:
            queue_data['IsDeadLetterQueue'] = True

        return queue_data

    def extract_all(self, queue_names: List[str] = None) -> None:
        """Extract all or specified SQS queues."""
        all_queue_urls = self.list_all_queues()

        # Filter by queue names if provided
        if queue_names:
            filtered_urls = [url for url in all_queue_urls
                           if self.get_queue_name_from_url(url) in queue_names]
            queue_urls = filtered_urls
        else:
            queue_urls = all_queue_urls

        print(f"Found {len(queue_urls)} SQS queue(s) to extract")

        all_queues = []

        for queue_url in queue_urls:
            queue_data = self.extract_queue(queue_url)
            all_queues.append(queue_data)

            # Save individual queue config
            queue_name = queue_data['QueueName']
            queue_output_dir = self.output_dir / 'sqs' / 'queues'
            queue_output_dir.mkdir(parents=True, exist_ok=True)

            with open(queue_output_dir / f"{queue_name}.json", 'w') as f:
                json.dump(queue_data, f, indent=2, default=str)

        # Save consolidated output
        output_file = self.output_dir / 'sqs' / 'all_queues.json'
        with open(output_file, 'w') as f:
            json.dump(all_queues, f, indent=2, default=str)

        # Create a summary with queue relationships (DLQ mappings)
        dlq_relationships = []
        for queue in all_queues:
            if 'RedrivePolicy' in queue['Attributes']:
                redrive = queue['Attributes']['RedrivePolicy']
                if isinstance(redrive, dict) and 'deadLetterTargetArn' in redrive:
                    dlq_arn = redrive['deadLetterTargetArn']
                    dlq_name = dlq_arn.split(':')[-1]
                    dlq_relationships.append({
                        'SourceQueue': queue['QueueName'],
                        'DeadLetterQueue': dlq_name,
                        'MaxReceiveCount': redrive.get('maxReceiveCount', 3)
                    })

        if dlq_relationships:
            with open(self.output_dir / 'sqs' / 'dlq_relationships.json', 'w') as f:
                json.dump(dlq_relationships, f, indent=2)

        print(f"Extraction complete. Output saved to: {output_file}")


def main():
    """Main execution function."""
    if len(sys.argv) < 4:
        print("Usage: python extract_sqs.py <profile> <region> <output_dir> [queue_names...]")
        sys.exit(1)

    profile = sys.argv[1]
    region = sys.argv[2]
    output_dir = sys.argv[3]
    queue_names = sys.argv[4:] if len(sys.argv) > 4 else None

    extractor = SQSExtractor(profile, region, output_dir)
    extractor.extract_all(queue_names)


if __name__ == "__main__":
    main()
