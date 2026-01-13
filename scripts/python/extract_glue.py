#!/usr/bin/env python3
"""
Extract AWS Glue job configurations, scripts, and Data Catalog from source account.
"""

import boto3
import json
import os
import sys
from pathlib import Path
from typing import Dict, List, Any
from urllib.parse import urlparse


class GlueExtractor:
    def __init__(self, profile: str, region: str, output_dir: str):
        """Initialize Glue extractor with AWS session."""
        self.session = boto3.Session(profile_name=profile, region_name=region)
        self.glue_client = self.session.client('glue')
        self.s3_client = self.session.client('s3')
        self.output_dir = Path(output_dir)
        self.output_dir.mkdir(parents=True, exist_ok=True)

    def list_all_jobs(self) -> List[str]:
        """List all Glue jobs in the account."""
        jobs = []
        paginator = self.glue_client.get_paginator('get_jobs')

        for page in paginator.paginate():
            for job in page['Jobs']:
                jobs.append(job['Name'])

        return jobs

    def get_job_configuration(self, job_name: str) -> Dict[str, Any]:
        """Get detailed configuration for a Glue job."""
        try:
            response = self.glue_client.get_job(JobName=job_name)
            job = response['Job']

            # Remove non-serializable and account-specific fields
            fields_to_remove = [
                'CreatedOn', 'LastModifiedOn', 'AllocatedCapacity'
            ]

            for field in fields_to_remove:
                job.pop(field, None)

            return job

        except Exception as e:
            print(f"Error getting configuration for job {job_name}: {e}")
            return {}

    def download_job_script(self, script_location: str, job_name: str) -> str:
        """Download Glue job script from S3."""
        try:
            # Parse S3 location
            parsed = urlparse(script_location)
            bucket = parsed.netloc
            key = parsed.path.lstrip('/')

            # Create output directory
            scripts_dir = self.output_dir / 'glue' / 'scripts'
            scripts_dir.mkdir(parents=True, exist_ok=True)

            # Determine file extension
            ext = Path(key).suffix or '.py'
            local_path = scripts_dir / f"{job_name}{ext}"

            # Download script
            self.s3_client.download_file(bucket, key, str(local_path))
            print(f"Downloaded script for {job_name} from {script_location}")

            return str(local_path)

        except Exception as e:
            print(f"Error downloading script for {job_name}: {e}")
            return ""

    def list_all_databases(self) -> List[str]:
        """List all Glue Data Catalog databases."""
        databases = []
        paginator = self.glue_client.get_paginator('get_databases')

        for page in paginator.paginate():
            for db in page['DatabaseList']:
                databases.append(db['Name'])

        return databases

    def get_database_configuration(self, database_name: str) -> Dict[str, Any]:
        """Get Glue database configuration."""
        try:
            response = self.glue_client.get_database(Name=database_name)
            db = response['Database']

            # Remove account-specific fields
            fields_to_remove = ['CreateTime', 'CatalogId', 'CreateTableDefaultPermissions']
            for field in fields_to_remove:
                db.pop(field, None)

            return db

        except Exception as e:
            print(f"Error getting database {database_name}: {e}")
            return {}

    def get_tables_in_database(self, database_name: str) -> List[Dict[str, Any]]:
        """Get all tables in a Glue database."""
        tables = []
        try:
            paginator = self.glue_client.get_paginator('get_tables')

            for page in paginator.paginate(DatabaseName=database_name):
                for table in page['TableList']:
                    # Remove account-specific fields
                    fields_to_remove = [
                        'CreateTime', 'UpdateTime', 'CreatedBy',
                        'IsRegisteredWithLakeFormation', 'CatalogId',
                        'VersionId'
                    ]
                    for field in fields_to_remove:
                        table.pop(field, None)

                    tables.append(table)

        except Exception as e:
            print(f"Error getting tables for database {database_name}: {e}")

        return tables

    def get_crawlers(self) -> List[Dict[str, Any]]:
        """Get all Glue crawlers."""
        crawlers = []
        try:
            paginator = self.glue_client.get_paginator('get_crawlers')

            for page in paginator.paginate():
                for crawler in page['Crawlers']:
                    # Remove account-specific fields
                    fields_to_remove = [
                        'CreationTime', 'LastUpdated', 'LastCrawl',
                        'Version', 'CrawlElapsedTime'
                    ]
                    for field in fields_to_remove:
                        crawler.pop(field, None)

                    crawlers.append(crawler)

        except Exception as e:
            print(f"Error getting crawlers: {e}")

        return crawlers

    def get_connections(self) -> List[Dict[str, Any]]:
        """Get all Glue connections."""
        connections = []
        try:
            paginator = self.glue_client.get_paginator('get_connections')

            for page in paginator.paginate():
                for conn in page['ConnectionList']:
                    # Remove account-specific fields
                    fields_to_remove = ['CreationTime', 'LastUpdatedTime']
                    for field in fields_to_remove:
                        conn.pop(field, None)

                    # Mask sensitive connection properties
                    if 'ConnectionProperties' in conn:
                        sensitive_keys = ['PASSWORD', 'SECRET_ID', 'API_KEY']
                        for key in sensitive_keys:
                            if key in conn['ConnectionProperties']:
                                conn['ConnectionProperties'][key] = '***MASKED***'

                    connections.append(conn)

        except Exception as e:
            print(f"Error getting connections: {e}")

        return connections

    def get_triggers(self) -> List[Dict[str, Any]]:
        """Get all Glue triggers."""
        triggers = []
        try:
            paginator = self.glue_client.get_paginator('get_triggers')

            for page in paginator.paginate():
                for trigger in page['Triggers']:
                    # Remove account-specific fields
                    fields_to_remove = ['Id']
                    for field in fields_to_remove:
                        trigger.pop(field, None)

                    triggers.append(trigger)

        except Exception as e:
            print(f"Error getting triggers: {e}")

        return triggers

    def extract_job(self, job_name: str) -> Dict[str, Any]:
        """Extract complete Glue job configuration and script."""
        print(f"Extracting Glue job: {job_name}")

        job_config = self.get_job_configuration(job_name)

        # Download script
        script_path = ""
        if 'Command' in job_config and 'ScriptLocation' in job_config['Command']:
            script_location = job_config['Command']['ScriptLocation']
            script_path = self.download_job_script(script_location, job_name)

        job_data = {
            'JobName': job_name,
            'Configuration': job_config,
            'ScriptPath': script_path
        }

        return job_data

    def extract_database(self, database_name: str) -> Dict[str, Any]:
        """Extract Glue database and its tables."""
        print(f"Extracting Glue database: {database_name}")

        db_config = self.get_database_configuration(database_name)
        tables = self.get_tables_in_database(database_name)

        database_data = {
            'DatabaseName': database_name,
            'Configuration': db_config,
            'Tables': tables
        }

        return database_data

    def extract_all(self, job_names: List[str] = None, database_names: List[str] = None) -> None:
        """Extract all or specified Glue resources."""
        # Extract jobs
        if job_names is None:
            job_names = self.list_all_jobs()

        print(f"Found {len(job_names)} Glue job(s) to extract")

        all_jobs = []
        for job_name in job_names:
            job_data = self.extract_job(job_name)
            all_jobs.append(job_data)

            # Save individual job config
            job_output_dir = self.output_dir / 'glue' / 'jobs'
            job_output_dir.mkdir(parents=True, exist_ok=True)

            with open(job_output_dir / f"{job_name}.json", 'w') as f:
                json.dump(job_data, f, indent=2, default=str)

        # Save all jobs
        if all_jobs:
            with open(self.output_dir / 'glue' / 'all_jobs.json', 'w') as f:
                json.dump(all_jobs, f, indent=2, default=str)

        # Extract databases
        if database_names is None:
            database_names = self.list_all_databases()

        print(f"Found {len(database_names)} Glue database(s) to extract")

        all_databases = []
        for db_name in database_names:
            db_data = self.extract_database(db_name)
            all_databases.append(db_data)

            # Save individual database config
            db_output_dir = self.output_dir / 'glue' / 'databases'
            db_output_dir.mkdir(parents=True, exist_ok=True)

            with open(db_output_dir / f"{db_name}.json", 'w') as f:
                json.dump(db_data, f, indent=2, default=str)

        # Save all databases
        if all_databases:
            with open(self.output_dir / 'glue' / 'all_databases.json', 'w') as f:
                json.dump(all_databases, f, indent=2, default=str)

        # Extract crawlers, connections, and triggers
        print("Extracting Glue crawlers, connections, and triggers...")

        crawlers = self.get_crawlers()
        connections = self.get_connections()
        triggers = self.get_triggers()

        # Save additional resources
        additional_resources = {
            'Crawlers': crawlers,
            'Connections': connections,
            'Triggers': triggers
        }

        with open(self.output_dir / 'glue' / 'additional_resources.json', 'w') as f:
            json.dump(additional_resources, f, indent=2, default=str)

        print(f"Extraction complete. Output saved to: {self.output_dir / 'glue'}")


def main():
    """Main execution function."""
    if len(sys.argv) < 4:
        print("Usage: python extract_glue.py <profile> <region> <output_dir> [job_names...] [--databases db1 db2...]")
        sys.exit(1)

    profile = sys.argv[1]
    region = sys.argv[2]
    output_dir = sys.argv[3]

    # Parse job names and database names
    job_names = []
    database_names = []
    parsing_databases = False

    for i in range(4, len(sys.argv)):
        if sys.argv[i] == '--databases':
            parsing_databases = True
        elif parsing_databases:
            database_names.append(sys.argv[i])
        else:
            job_names.append(sys.argv[i])

    extractor = GlueExtractor(profile, region, output_dir)
    extractor.extract_all(
        job_names if job_names else None,
        database_names if database_names else None
    )


if __name__ == "__main__":
    main()
