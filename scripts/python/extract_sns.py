#!/usr/bin/env python3
"""
Extract AWS SNS topic configurations and subscriptions from source account.
"""

import boto3
import json
import sys
from pathlib import Path
from typing import Dict, List, Any


class SNSExtractor:
    def __init__(self, profile: str, region: str, output_dir: str):
        """Initialize SNS extractor with AWS session."""
        self.session = boto3.Session(profile_name=profile, region_name=region)
        self.sns_client = self.session.client('sns')
        self.output_dir = Path(output_dir)
        self.output_dir.mkdir(parents=True, exist_ok=True)

    def list_all_topics(self) -> List[str]:
        """List all SNS topic ARNs in the account."""
        topics = []
        try:
            paginator = self.sns_client.get_paginator('list_topics')

            for page in paginator.paginate():
                for topic in page['Topics']:
                    topics.append(topic['TopicArn'])

        except Exception as e:
            print(f"Error listing topics: {e}")

        return topics

    def get_topic_name_from_arn(self, topic_arn: str) -> str:
        """Extract topic name from topic ARN."""
        return topic_arn.split(':')[-1]

    def get_topic_attributes(self, topic_arn: str) -> Dict[str, Any]:
        """Get all attributes for an SNS topic."""
        try:
            response = self.sns_client.get_topic_attributes(TopicArn=topic_arn)
            attributes = response.get('Attributes', {})

            # Remove account-specific attributes
            fields_to_remove = [
                'TopicArn', 'Owner', 'SubscriptionsPending',
                'SubscriptionsConfirmed', 'SubscriptionsDeleted',
                'EffectiveDeliveryPolicy'
            ]

            for field in fields_to_remove:
                attributes.pop(field, None)

            # Parse JSON fields
            json_fields = ['Policy', 'DeliveryPolicy']
            for field in json_fields:
                if field in attributes:
                    try:
                        attributes[field] = json.loads(attributes[field])
                    except:
                        pass

            return attributes

        except Exception as e:
            print(f"Error getting attributes for topic {topic_arn}: {e}")
            return {}

    def get_topic_subscriptions(self, topic_arn: str) -> List[Dict[str, Any]]:
        """Get all subscriptions for an SNS topic."""
        subscriptions = []
        try:
            paginator = self.sns_client.get_paginator('list_subscriptions_by_topic')

            for page in paginator.paginate(TopicArn=topic_arn):
                for sub in page['Subscriptions']:
                    # Get subscription attributes for more details
                    sub_arn = sub['SubscriptionArn']

                    if sub_arn != 'PendingConfirmation':
                        try:
                            attr_response = self.sns_client.get_subscription_attributes(
                                SubscriptionArn=sub_arn
                            )
                            sub_attributes = attr_response.get('Attributes', {})

                            # Parse JSON fields
                            if 'FilterPolicy' in sub_attributes:
                                try:
                                    sub_attributes['FilterPolicy'] = json.loads(
                                        sub_attributes['FilterPolicy']
                                    )
                                except:
                                    pass

                            if 'RedrivePolicy' in sub_attributes:
                                try:
                                    sub_attributes['RedrivePolicy'] = json.loads(
                                        sub_attributes['RedrivePolicy']
                                    )
                                except:
                                    pass

                            subscription_data = {
                                'Protocol': sub['Protocol'],
                                'Endpoint': sub['Endpoint'],
                                'Attributes': sub_attributes
                            }

                        except Exception as e:
                            # Fallback to basic subscription info
                            subscription_data = {
                                'Protocol': sub['Protocol'],
                                'Endpoint': sub['Endpoint'],
                                'Attributes': {}
                            }

                    else:
                        # Pending confirmation subscription
                        subscription_data = {
                            'Protocol': sub['Protocol'],
                            'Endpoint': sub['Endpoint'],
                            'Status': 'PendingConfirmation'
                        }

                    # Remove account-specific fields
                    if 'Attributes' in subscription_data:
                        fields_to_remove = [
                            'SubscriptionArn', 'TopicArn', 'Owner',
                            'ConfirmationWasAuthenticated', 'PendingConfirmation'
                        ]
                        for field in fields_to_remove:
                            subscription_data['Attributes'].pop(field, None)

                    subscriptions.append(subscription_data)

        except Exception as e:
            print(f"Error getting subscriptions for topic {topic_arn}: {e}")

        return subscriptions

    def get_topic_tags(self, topic_arn: str) -> Dict[str, str]:
        """Get tags for an SNS topic."""
        try:
            response = self.sns_client.list_tags_for_resource(ResourceArn=topic_arn)
            tags = {}
            for tag in response.get('Tags', []):
                tags[tag['Key']] = tag['Value']
            return tags
        except Exception as e:
            print(f"Error getting tags for topic {topic_arn}: {e}")
            return {}

    def extract_topic(self, topic_arn: str) -> Dict[str, Any]:
        """Extract complete SNS topic configuration."""
        topic_name = self.get_topic_name_from_arn(topic_arn)
        print(f"Extracting SNS topic: {topic_name}")

        topic_data = {
            'TopicName': topic_name,
            'TopicArn': topic_arn,
            'Attributes': self.get_topic_attributes(topic_arn),
            'Subscriptions': self.get_topic_subscriptions(topic_arn),
            'Tags': self.get_topic_tags(topic_arn)
        }

        # Determine if this is a FIFO topic
        topic_data['IsFifo'] = topic_name.endswith('.fifo')

        return topic_data

    def extract_all(self, topic_names: List[str] = None) -> None:
        """Extract all or specified SNS topics."""
        all_topic_arns = self.list_all_topics()

        # Filter by topic names if provided
        if topic_names:
            filtered_arns = [arn for arn in all_topic_arns
                           if self.get_topic_name_from_arn(arn) in topic_names]
            topic_arns = filtered_arns
        else:
            topic_arns = all_topic_arns

        print(f"Found {len(topic_arns)} SNS topic(s) to extract")

        all_topics = []

        for topic_arn in topic_arns:
            topic_data = self.extract_topic(topic_arn)
            all_topics.append(topic_data)

            # Save individual topic config
            topic_name = topic_data['TopicName']
            topic_output_dir = self.output_dir / 'sns' / 'topics'
            topic_output_dir.mkdir(parents=True, exist_ok=True)

            with open(topic_output_dir / f"{topic_name}.json", 'w') as f:
                json.dump(topic_data, f, indent=2, default=str)

        # Save consolidated output
        output_file = self.output_dir / 'sns' / 'all_topics.json'
        with open(output_file, 'w') as f:
            json.dump(all_topics, f, indent=2, default=str)

        # Create a summary of subscription types
        subscription_summary = {}
        for topic in all_topics:
            topic_name = topic['TopicName']
            subscription_summary[topic_name] = {
                'total_subscriptions': len(topic['Subscriptions']),
                'by_protocol': {}
            }

            for sub in topic['Subscriptions']:
                protocol = sub['Protocol']
                if protocol not in subscription_summary[topic_name]['by_protocol']:
                    subscription_summary[topic_name]['by_protocol'][protocol] = 0
                subscription_summary[topic_name]['by_protocol'][protocol] += 1

        with open(self.output_dir / 'sns' / 'subscription_summary.json', 'w') as f:
            json.dump(subscription_summary, f, indent=2)

        print(f"Extraction complete. Output saved to: {output_file}")


def main():
    """Main execution function."""
    if len(sys.argv) < 4:
        print("Usage: python extract_sns.py <profile> <region> <output_dir> [topic_names...]")
        sys.exit(1)

    profile = sys.argv[1]
    region = sys.argv[2]
    output_dir = sys.argv[3]
    topic_names = sys.argv[4:] if len(sys.argv) > 4 else None

    extractor = SNSExtractor(profile, region, output_dir)
    extractor.extract_all(topic_names)


if __name__ == "__main__":
    main()
