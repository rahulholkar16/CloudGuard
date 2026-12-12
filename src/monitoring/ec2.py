import boto3

ec2 = boto3.client("ec2")

def monitor_ec2():

    instances = []

    paginator = ec2.get_paginator("describe_instances")

    for page in paginator.paginate():
        for reservation in page["Reservations"]:
            for instance in reservation["Instances"]:

                tags = {
                    tag["Key"]: tag["Value"]
                    for tag in instance.get("Tags", [])
                }

                instances.append({
                    "instance_id": instance["InstanceId"],
                    "name": tags.get("Name", "Unnamed"),
                    "instance_type": instance["InstanceType"],
                    "state": instance["State"]["Name"],
                    "public_ip": instance.get("PublicIpAddress"),
                    "private_ip": instance.get("PrivateIpAddress")
                })

    return {
        "total": len(instances),
        "running": sum(
            i["state"] == "running"
            for i in instances
        ),
        "stopped": sum(
            i["state"] == "stopped"
            for i in instances
        ),
        "instances": instances
    }