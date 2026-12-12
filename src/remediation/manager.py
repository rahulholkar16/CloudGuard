import logging

from remediation.config import (
    get_mode,
    RemediationMode
)

from remediation.security_group import (
    remediate_security_group
)

from remediation.s3 import remediate_s3


logger = logging.getLogger(__name__)


def process_remediation(report):

    mode = get_mode()

    results = []

    if mode == RemediationMode.MONITOR:

        return {
            "mode": mode.value,
            "applied": 0,
            "planned": 0,
            "failed": 0,
            "actions": []
        }

    # Do not remediate incomplete scans

    if report.get("status") != "completed":

        return {
            "mode": mode.value,
            "status": "SKIPPED",
            "reason": "Monitoring scan incomplete",
            "actions": []
        }

    resources = report.get("resources", {})

    tasks = []

    processed_rules = set()

    # Security Group remediation tasks

    for finding in resources.get(
        "security_groups", {}
    ).get("findings", []):

        rule_id = finding["rule_id"]

        if rule_id in processed_rules:
            continue

        processed_rules.add(rule_id)

        tasks.append(
            (remediate_security_group, finding)
        )

    # S3 remediation tasks

    for bucket in resources.get(
        "s3", {}
    ).get("buckets", []):

        if bucket.get("findings") and not bucket.get("errors"):

            tasks.append(
                (remediate_s3, bucket)
            )

    # Execute remediation tasks

    for handler, resource in tasks:

        try:

            result = handler(resource, mode)

            results.append(result)

        except Exception:

            logger.exception("Remediation failed")

            results.append({
                "status": "FAILED",
                "handler": handler.__name__,
                "resource_id": (
                    resource.get("group_id")
                    or resource.get("bucket_name")
                )
            })

    return {
        "mode": mode.value,

        "applied": sum(
            r["status"] == "APPLIED"
            for r in results
        ),

        "planned": sum(
            r["status"] == "PLANNED"
            for r in results
        ),

        "skipped": sum(
            r["status"] == "SKIPPED"
            for r in results
        ),

        "failed": sum(
            r["status"] == "FAILED"
            for r in results
        ),

        "actions": results
    }