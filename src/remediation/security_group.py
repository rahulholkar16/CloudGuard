import boto3

from remediation.config import (
    RemediationMode,
    is_authorized
)

ec2 = boto3.client("ec2")


def remediate_security_group(finding, mode):

    group_id = finding["group_id"]
    rule_id = finding["rule_id"]

    result = {
        "service": "security_groups",
        "resource_id": group_id,
        "rule_id": rule_id,
        "action": "REVOKE_PUBLIC_ADMIN_ACCESS",
        "status": "SKIPPED"
    }

    # Verify resource tags

    response = ec2.describe_security_groups(
        GroupIds=[group_id]
    )

    group = response["SecurityGroups"][0]

    if not is_authorized(group.get("Tags", [])):

        result["reason"] = "Resource not authorized"

        return result

    # Recheck the current rule

    rules = ec2.describe_security_group_rules(
        Filters=[
            {
                "Name": "group-id",
                "Values": [group_id]
            }
        ]
    )

    rule = next(
        (
            r for r in rules["SecurityGroupRules"]
            if r["SecurityGroupRuleId"] == rule_id
        ),
        None
    )

    if not rule or rule["IsEgress"]:

        result["reason"] = "Inbound rule no longer exists"

        return result

    public = (
        rule.get("CidrIpv4") == "0.0.0.0/0"
        or rule.get("CidrIpv6") == "::/0"
    )

    # Only remove dedicated SSH or RDP TCP rules

    dedicated_admin_rule = (
        rule["IpProtocol"] in ["tcp", "6"]
        and rule.get("FromPort") in [22, 3389]
        and rule.get("FromPort") == rule.get("ToPort")
    )

    if not public or not dedicated_admin_rule:

        result["reason"] = (
            "Rule requires manual review"
        )

        return result

    # Dry-run mode

    if mode == RemediationMode.DRY_RUN:

        result["status"] = "PLANNED"

        return result

    # Apply remediation

    if mode == RemediationMode.AUTO_REMEDIATE:

        ec2.revoke_security_group_ingress(
            GroupId=group_id,
            SecurityGroupRuleIds=[rule_id]
        )

        result["status"] = "APPLIED"

    return result