
import json
import logging
import os
import uuid

from datetime import datetime, timezone

# Resource Monitoring
from monitoring.ec2 import monitor_ec2
from monitoring.ebs import monitor_ebs
from monitoring.s3 import monitor_s3
from monitoring.security_group import monitor_security_groups

# Incident Management
from incidents.manager import process_incidents

# Auto-Remediation
from remediation.manager import process_remediation

# Observability
from observability.metrics import publish_metrics
from observability.audit import save_audit_logs


logger = logging.getLogger(__name__)
logger.setLevel(logging.INFO)


def lambda_handler(event, context):

    request_id = (
        context.aws_request_id
        if context
        else str(uuid.uuid4())
    )

    event = event or {}

    report = {
        "project": "CloudGuard",
        "version": "8.6",
        "request_id": request_id,
        "source": event.get("source", "manual"),
        "timestamp": datetime.now(timezone.utc).isoformat(),
        "region": os.getenv("AWS_REGION", "ap-south-1"),
        "status": "completed",
        "resources": {},
        "incidents": {},
        "remediation": {},
        "observability": {},
        "errors": []
    }

    logger.info(
        "CloudGuard execution started: %s",
        request_id
    )

    # ==========================================
    # 1. RESOURCE MONITORING
    # ==========================================

    monitors = {
        "ec2": monitor_ec2,
        "ebs": monitor_ebs,
        "s3": monitor_s3,
        "security_groups": monitor_security_groups
    }

    for name, monitor in monitors.items():

        try:

            logger.info("Monitoring service: %s", name)

            report["resources"][name] = monitor()

        except Exception as error:

            logger.exception(
                "Monitoring failed for %s", name
            )

            report["errors"].append({
                "service": name,
                "message": str(error)
            })

    # ==========================================
    # 2. VALIDATE S3 MONITORING RESULTS
    # ==========================================

    s3_results = report["resources"].get("s3", {})

    for bucket in s3_results.get("buckets", []):

        if bucket.get("errors"):

            report["errors"].append({
                "service": "s3",
                "bucket": bucket["bucket_name"],
                "message": "Bucket scan incomplete",
                "details": bucket["errors"]
            })

    if report["errors"]:
        report["status"] = "partial_failure"

    # ==========================================
    # 3. INCIDENT MANAGEMENT
    # ==========================================

    try:

        logger.info("Starting incident processing")

        report["incidents"] = process_incidents(report)

        logger.info(
            "Incident processing completed: %s",
            report["incidents"]
        )

    except Exception as error:

        logger.exception("Incident processing failed")

        report["status"] = "partial_failure"

        report["incidents"] = {
            "status": "FAILED",
            "message": str(error)
        }

        report["errors"].append({
            "service": "incidents",
            "message": str(error)
        })

    # ==========================================
    # 4. AUTOMATED RESOURCE REMEDIATION
    # ==========================================

    try:

        logger.info("Starting remediation processing")

        report["remediation"] = process_remediation(report)

        if report["remediation"].get("failed", 0) > 0:

            report["status"] = "partial_failure"

            report["errors"].append({
                "service": "remediation",
                "message": "One or more actions failed"
            })

    except Exception as error:

        logger.exception("Remediation processing failed")

        report["status"] = "partial_failure"

        report["remediation"] = {
            "status": "FAILED",
            "message": str(error)
        }

        report["errors"].append({
            "service": "remediation",
            "message": str(error)
        })

    # ==========================================
    # 5. REMEDIATION AUDIT HISTORY
    # ==========================================

    try:

        logger.info("Saving remediation audit logs")

        report["observability"]["audit"] = save_audit_logs(
            report,
            request_id
        )

    except Exception as error:

        logger.exception("Audit storage failed")

        report["status"] = "partial_failure"

        report["observability"]["audit"] = {
            "status": "FAILED",
            "message": str(error)
        }

        report["errors"].append({
            "service": "audit",
            "message": str(error)
        })

    # ==========================================
    # 6. CLOUDWATCH CUSTOM METRICS
    # ==========================================

    try:

        logger.info("Publishing CloudWatch metrics")

        report["observability"]["metrics"] = publish_metrics(
            report
        )

    except Exception as error:

        logger.exception("Metric publishing failed")

        report["status"] = "partial_failure"

        report["observability"]["metrics"] = {
            "status": "FAILED",
            "message": str(error)
        }

        report["errors"].append({
            "service": "cloudwatch",
            "message": str(error)
        })

    # ==========================================
    # 7. FINAL EXECUTION REPORT
    # ==========================================

    logger.info(
        "CloudGuard execution completed: %s",
        report["status"]
    )

    print(json.dumps(report, indent=2))

    return report


# Local execution
if __name__ == "__main__":

    lambda_handler({}, None)
