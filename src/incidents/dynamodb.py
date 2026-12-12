import os
import boto3

dynamodb = boto3.resource("dynamodb")


def get_table():

    return dynamodb.Table(
        os.environ["DYNAMODB_TABLE"]
    )


def get_incident(issue_id):

    response = get_table().get_item(
        Key={"issue_id": issue_id},
        ConsistentRead=True
    )

    return response.get("Item")


def save_incident(incident):

    get_table().put_item(
        Item=incident
    )


def update_last_seen(issue_id, timestamp):

    get_table().update_item(
        Key={
            "issue_id": issue_id
        },
        UpdateExpression="SET last_seen = :time",
        ExpressionAttributeValues={
            ":time": timestamp
        }
    )


def mark_notified(issue_id, message_id):

    get_table().update_item(
        Key={
            "issue_id": issue_id
        },
        UpdateExpression=(
            "SET notification_sent = :sent, "
            "message_id = :mid"
        ),
        ExpressionAttributeValues={
            ":sent": True,
            ":mid": message_id
        }
    )


def get_open_incidents():

    table = get_table()

    incidents = []

    kwargs = {
        "ConsistentRead": True
    }

    while True:

        response = table.scan(**kwargs)

        incidents.extend([
            item
            for item in response.get("Items", [])
            if item.get("status") == "OPEN"
        ])

        last_key = response.get(
            "LastEvaluatedKey"
        )

        if not last_key:
            break

        kwargs["ExclusiveStartKey"] = last_key

    return incidents


def resolve_incident(issue_id, timestamp):

    get_table().update_item(
        Key={
            "issue_id": issue_id
        },
        UpdateExpression=(
            "SET #status = :status, "
            "resolved_at = :time"
        ),
        ExpressionAttributeNames={
            "#status": "status"
        },
        ExpressionAttributeValues={
            ":status": "RESOLVED",
            ":time": timestamp
        }
    )