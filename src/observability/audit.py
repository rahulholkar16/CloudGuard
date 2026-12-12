
import os
import boto3
import hashlib
import json
import logging

from botocore.exceptions import ClientError

dynamodb = boto3.resource("dynamodb")

logger = logging.getLogger(__name__)


def save_audit_logs(report, request_id):

    table = dynamodb.Table(
        os.environ["AUDIT_TABLE"]
    )

    remediation = report.get("remediation", {})

    actions = remediation.get("actions", [])

    stored = 0

    for action in actions:

        status = action.get("status")

        # Skip unnecessary repeated audit records
        if status not in ["APPLIED", "FAILED"]:
            continue

        raw_id = json.dumps(
            [request_id, action],
            sort_keys=True
        )

        audit_id = hashlib.sha256(
            raw_id.encode()
        ).hexdigest()

        item = {
            "audit_id": audit_id,
            "request_id": request_id,
            "timestamp": report["timestamp"],
            "mode": remediation.get("mode", "UNKNOWN"),
            **action
        }

        try:

            table.put_item(
                Item=item,
                ConditionExpression=(
                    "attribute_not_exists(audit_id)"
                )
            )

            stored += 1

        except ClientError as error:

            if error.response["Error"]["Code"] == (
                "ConditionalCheckFailedException"
            ):
                continue

            raise

    logger.info(
        "Saved %s remediation audit records",
        stored
    )

    return {
        "records_saved": stored,
        "status": "SUCCESS"
    }
