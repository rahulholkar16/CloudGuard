import os
from enum import Enum


class RemediationMode(str, Enum):

    MONITOR = "MONITOR"
    DRY_RUN = "DRY_RUN"
    AUTO_REMEDIATE = "AUTO_REMEDIATE"


TAG_KEY = "CloudGuard:AutoRemediate"
TAG_VALUE = "true"


def get_mode():

    value = os.getenv(
        "REMEDIATION_MODE",
        "MONITOR"
    )

    try:
        return RemediationMode(value)

    except ValueError:
        return RemediationMode.MONITOR


def is_authorized(tags):

    return any(
        tag.get("Key") == TAG_KEY
        and tag.get("Value") == TAG_VALUE
        for tag in tags
    )