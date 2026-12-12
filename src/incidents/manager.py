import os

from incidents.fingerprint import generate_issue_id

from incidents.dynamodb import (
    get_incident,
    save_incident,
    update_last_seen,
    mark_notified,
    get_open_incidents,
    resolve_incident
)

from notifications.sns import send_notification


def extract_findings(report):

    findings = []

    resources = report.get("resources", {})

    region = os.getenv("AWS_REGION") or os.getenv(
        "AWS_DEFAULT_REGION", "ap-south-1"
    )

    # Security Group Issues

    for issue in resources.get(
        "security_groups", {}
    ).get("findings", []):

        findings.append({
            "service": "security_groups",
            "resource_id": issue["rule_id"],
            "issue_type": f"PUBLIC_PORT_{issue['port']}",
            "severity": "HIGH",
            "description": (
                f"Public access on port {issue['port']} "
                f"from {issue['cidr']}"
            )
        })

    # S3 Issues

    for bucket in resources.get(
        "s3", {}
    ).get("buckets", []):

        for issue in bucket.get("findings", []):

            findings.append({
                "service": "s3",
                "resource_id": bucket["bucket_name"],
                "issue_type": issue,
                "severity": "WARNING",
                "description": issue
            })

    # Unused EBS Volumes

    for volume in resources.get(
        "ebs", {}
    ).get("unused_volumes", []):

        findings.append({
            "service": "ebs",
            "resource_id": volume["volume_id"],
            "issue_type": "UNUSED_VOLUME",
            "severity": "WARNING",
            "description": (
                f"Unused EBS volume: "
                f"{volume['size_gb']} GB"
            )
        })

    # Unencrypted EBS Volumes

    for volume in resources.get(
        "ebs", {}
    ).get("volumes", []):

        if not volume.get("encrypted", True):

            findings.append({
                "service": "ebs",
                "resource_id": volume["volume_id"],
                "issue_type": "UNENCRYPTED_VOLUME",
                "severity": "WARNING",
                "description": "EBS encryption is disabled"
            })

    for finding in findings:
        finding["region"] = region

    return findings


def process_incidents(report):

    timestamp = report["timestamp"]

    findings = extract_findings(report)

    current_issue_ids = set()

    new_alerts = {}

    skipped = 0
    resolved = 0

    for finding in findings:

        issue_id = generate_issue_id(
            finding["service"],
            f"{finding['region']}:{finding['resource_id']}",
            finding["issue_type"]
        )

        if issue_id in current_issue_ids:
            continue

        current_issue_ids.add(issue_id)

        existing = get_incident(issue_id)

        # New or reopened incident

        if not existing or existing["status"] == "RESOLVED":

            incident = {
                **finding,
                "issue_id": issue_id,
                "status": "OPEN",
                "first_seen": timestamp,
                "last_seen": timestamp,
                "notification_sent": False
            }

            save_incident(incident)

            new_alerts[issue_id] = incident

        # Existing incident

        else:

            update_last_seen(
                issue_id,
                timestamp
            )

            if not existing.get("notification_sent"):

                new_alerts[issue_id] = existing

            else:

                skipped += 1

    # Send only new or previously unsent alerts

    if new_alerts:

        messages = []

        for incident in new_alerts.values():

            messages.append(
                f"Severity: {incident['severity']}\n"
                f"Service: {incident['service']}\n"
                f"Resource: {incident['resource_id']}\n"
                f"Issue: {incident['description']}"
            )

        message = (
            "CloudGuard Security Alert\n\n"
            f"Timestamp: {timestamp}\n"
            f"New Issues: {len(new_alerts)}\n\n"
            + "\n\n--------------------\n\n".join(messages)
        )

        message_id = send_notification(
            subject=(
                f"CloudGuard: {len(new_alerts)} "
                f"New Issues Detected"
            ),
            message=message
        )

        for issue_id in new_alerts:

            mark_notified(
                issue_id,
                message_id
            )

    # Resolve missing incidents only after a complete scan

    if report.get("status") == "completed" and not report.get("errors"):

        region = os.getenv("AWS_REGION") or os.getenv(
            "AWS_DEFAULT_REGION", "ap-south-1"
        )

        for incident in get_open_incidents():

            service = incident["service"]

            if incident.get("region") != region:
                continue

            if service not in report.get("resources", {}):
                continue

            if incident["issue_id"] not in current_issue_ids:

                resolve_incident(
                    incident["issue_id"],
                    timestamp
                )

                resolved += 1

    return {
        "detected": len(current_issue_ids),
        "new_alerts": len(new_alerts),
        "duplicates_skipped": skipped,
        "resolved": resolved,
        "email_published": bool(new_alerts)
    }