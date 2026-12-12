import boto3

from botocore.exceptions import ClientError

from remediation.config import (
    RemediationMode,
    is_authorized
)


PUBLIC_ACCESS_CONFIG = {
    "BlockPublicAcls": True,
    "IgnorePublicAcls": True,
    "BlockPublicPolicy": True,
    "RestrictPublicBuckets": True
}


def remediate_s3(bucket, mode):

    name = bucket["bucket_name"]
    region = bucket["region"]

    s3 = boto3.client(
        "s3",
        region_name=region
    )

    result = {
        "service": "s3",
        "resource_id": name,
        "action": "ENABLE_BLOCK_PUBLIC_ACCESS",
        "status": "SKIPPED"
    }

    # Verify bucket tags

    try:

        response = s3.get_bucket_tagging(
            Bucket=name
        )

        tags = response.get("TagSet", [])

    except ClientError as error:

        if error.response["Error"]["Code"] == "NoSuchTagSet":
            tags = []
        else:
            raise

    if not is_authorized(tags):

        result["reason"] = "Bucket not authorized"

        return result

    # Dry-run mode

    if mode == RemediationMode.DRY_RUN:

        result["status"] = "PLANNED"
        result["configuration"] = PUBLIC_ACCESS_CONFIG

        return result

    # Apply remediation

    if mode == RemediationMode.AUTO_REMEDIATE:

        s3.put_public_access_block(
            Bucket=name,
            PublicAccessBlockConfiguration=PUBLIC_ACCESS_CONFIG
        )

        result["status"] = "APPLIED"

    return result