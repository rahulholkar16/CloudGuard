import boto3
from botocore.exceptions import ClientError

s3 = boto3.client("s3")


def monitor_s3():

    buckets = []

    paginator = s3.get_paginator("list_buckets")

    for page in paginator.paginate():
        for bucket in page["Buckets"]:

            name = bucket["Name"]

            report = {
                "bucket_name": name,
                "block_public_access": None,
                "public_policy": None,
                "findings": [],
                "errors": []
            }

            try:
                response = s3.get_bucket_location(
                    Bucket=name
                )

                region = response["LocationConstraint"]

                region = region or "us-east-1"

                if region == "EU":
                    region = "eu-west-1"

                client = boto3.client(
                    "s3",
                    region_name=region
                )

                report["region"] = region

            except ClientError as error:
                report["errors"].append(
                    error.response["Error"]["Code"]
                )
                buckets.append(report)
                continue

            try:
                response = client.get_public_access_block(
                    Bucket=name
                )

                config = response[
                    "PublicAccessBlockConfiguration"
                ]

                report["block_public_access"] = config

                if not all(config.values()):
                    report["findings"].append(
                        "Incomplete bucket public access protection"
                    )

            except ClientError as error:

                code = error.response["Error"]["Code"]

                if code == "NoSuchPublicAccessBlockConfiguration":
                    report["findings"].append(
                        "Bucket-level public access block missing"
                    )
                else:
                    report["errors"].append(code)

            try:
                response = client.get_bucket_policy_status(
                    Bucket=name
                )

                is_public = response[
                    "PolicyStatus"
                ]["IsPublic"]

                report["public_policy"] = is_public

                if is_public:
                    report["findings"].append(
                        "Public bucket policy detected"
                    )

            except ClientError as error:

                code = error.response["Error"]["Code"]

                if code == "NoSuchBucketPolicy":
                    report["public_policy"] = False
                else:
                    report["errors"].append(code)

            buckets.append(report)

    return {
        "total": len(buckets),
        "buckets_with_findings": sum(
            bool(b["findings"])
            for b in buckets
        ),
        "buckets": buckets
    }