import hashlib
import json


def generate_issue_id(
    service,
    resource_id,
    issue_type
):

    data = {
        "service": service,
        "resource_id": resource_id,
        "issue_type": issue_type
    }

    raw = json.dumps(data, sort_keys=True)

    return hashlib.sha256(
        raw.encode()
    ).hexdigest()