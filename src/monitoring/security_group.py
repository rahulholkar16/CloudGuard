import boto3

ec2 = boto3.client("ec2")


def monitor_security_groups():

    findings = []

    paginator = ec2.get_paginator(
        "describe_security_group_rules"
    )

    for page in paginator.paginate():

        for rule in page["SecurityGroupRules"]:

            if rule["IsEgress"]:
                continue

            cidr = (
                rule.get("CidrIpv4")
                or rule.get("CidrIpv6")
            )

            if cidr not in ["0.0.0.0/0", "::/0"]:
                continue

            protocol = rule["IpProtocol"]

            for port in [22, 3389]:

                exposed = (
                    protocol == "-1"
                    or (
                        protocol in ["tcp", "6"]
                        and rule.get("FromPort", -1)
                        <= port
                        <= rule.get("ToPort", -1)
                    )
                )

                if exposed:

                    findings.append({
                        "group_id": rule["GroupId"],
                        "rule_id": rule["SecurityGroupRuleId"],
                        "port": port,
                        "cidr": cidr,
                        "severity": "HIGH",
                        "issue": "Public administrative access"
                    })

    return {
        "total_findings": len(findings),
        "findings": findings
    }