import boto3

ec2 = boto3.client("ec2")


def monitor_ebs():

    volumes = []

    paginator = ec2.get_paginator(
        "describe_volumes"
    )

    for page in paginator.paginate():

        for volume in page["Volumes"]:

            volumes.append({
                "volume_id": volume["VolumeId"],
                "size_gb": volume["Size"],
                "volume_type": volume["VolumeType"],
                "state": volume["State"],
                "encrypted": volume["Encrypted"]
            })

    unused = [
        volume for volume in volumes
        if volume["state"] == "available"
    ]

    return {
        "total": len(volumes),
        "unused_count": len(unused),
        "unused_storage_gb": sum(
            volume["size_gb"]
            for volume in unused
        ),
        "unused_volumes": unused,
        "volumes": volumes
    }