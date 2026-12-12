import boto3
import logging
import os

METRIC_NAMESPACE = os.getenv(
    "METRIC_NAMESPACE",
    "CloudGuard"
)

cloudwatch = boto3.client("cloudwatch")

logger = logging.getLogger(__name__)


def publish_metrics(report):

    resources = report.get("resources", {})
    incidents = report.get("incidents", {})
    remediation = report.get("remediation", {})

    ec2 = resources.get("ec2", {})
    ebs = resources.get("ebs", {})
    s3 = resources.get("s3", {})
    security_groups = resources.get(
        "security_groups", {}
    )

    metrics = {
        "EC2Running": ec2.get("running"),
        "EC2Stopped": ec2.get("stopped"),
        "UnusedEBSVolumes": ebs.get("unused_count"),
        "S3SecurityFindings": s3.get(
            "buckets_with_findings"
        ),
        "SecurityGroupFindings": security_groups.get(
            "total_findings"
        ),
        "NewIncidents": incidents.get("new_alerts"),
        "ResolvedIncidents": incidents.get("resolved"),
        "RemediationApplied": remediation.get("applied"),
        "RemediationFailed": remediation.get("failed"),
        "MonitoringErrors": len(report.get("errors", []))
    }

    metric_data = [
        {
            "MetricName": name,
            "Value": value,
            "Unit": "Count"
        }
        for name, value in metrics.items()
        if value is not None
    ]

    cloudwatch.put_metric_data(
        Namespace=METRIC_NAMESPACE,
        MetricData=metric_data
    )

    logger.info(
        "Published %s CloudGuard metrics",
        len(metric_data)
    )

    return {
        "namespace": METRIC_NAMESPACE,
        "published": len(metric_data),
        "status": "SUCCESS"
    }
