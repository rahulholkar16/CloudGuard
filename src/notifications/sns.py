import os
import boto3

sns = boto3.client("sns")


def send_notification(subject, message):

    response = sns.publish(
        TopicArn=os.environ["SNS_TOPIC_ARN"],
        Subject=subject,
        Message=message
    )

    return response["MessageId"]