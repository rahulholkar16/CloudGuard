# CloudGuard

**Automated AWS Resource Monitoring & Remediation**

CloudGuard is a serverless DevSecOps project I built to learn how cloud monitoring, incident management, infrastructure automation and controlled remediation work together.

The project periodically checks AWS resources for operational and security issues, records incidents, sends notifications for new findings, and can remediate selected misconfigurations when explicitly authorized.

## Architecture

```mermaid
flowchart LR
    EB["EventBridge Scheduler"] --> L["AWS Lambda<br/>Python + Boto3"]
    L --> EC2["EC2"]
    L --> EBS["EBS"]
    L --> S3["S3"]
    L --> SG["Security Groups"]
    L --> DB["DynamoDB<br/>Incidents"]
    L --> SNS["SNS alerts"]
    SNS --> Email["Email"]
    L --> CW["CloudWatch<br/>Logs & metrics"]
    CW --> Alarm["CloudWatch alarms"]
    Alarm --> SNS
    L --> R["Controlled remediation"]
    R --> S3
    R --> SG
    R --> Audit["DynamoDB<br/>Remediation audit"]
```

## Features

| AWS service | Monitoring and automation |
| --- | --- |
| EC2 | Inventory and instance state monitoring |
| EBS | Detect unused and unencrypted volumes |
| S3 | Check public access protection and bucket security findings |
| Security Groups | Detect publicly accessible SSH and RDP rules |
| DynamoDB | Track incident state and remediation audit history |
| SNS | Send operational and security alerts by email |
| CloudWatch | Publish custom metrics, execution logs, dashboards and alarms |
| EventBridge Scheduler | Trigger monitoring on a configurable schedule |

### Incident lifecycle

CloudGuard generates a deterministic fingerprint for each finding. DynamoDB stores incident records and helps avoid repeated notifications for previously notified open incidents.

```mermaid
flowchart TD
    A["Scheduled or manual invocation"] --> B["Scan AWS resources"]
    B --> C["Extract findings"]
    C --> D{"Existing open incident?"}
    D -->|No| E["Create or reopen incident"]
    D -->|Yes| F["Update existing incident"]
    E --> G{"Notification already sent?"}
    F --> G
    G -->|No| H["Publish SNS notification"]
    G -->|Yes| I["Avoid duplicate notification"]
    B --> J{"Scan complete?"}
    J -->|Yes| K["Resolve incidents no longer detected"]
    J -->|No| M["Avoid false resolution"]
```

Notification deduplication is application-level; it does not guarantee exactly-once delivery.

## Automated remediation

CloudGuard supports three operating modes:

| Mode | Behavior |
| --- | --- |
| `MONITOR` | Detect and report findings without remediation |
| `DRY_RUN` | Preview eligible remediation actions without changing resources |
| `AUTO_REMEDIATE` | Apply supported actions where authorization and resource safeguards permit |

Supported corrective actions:

- Enable all four S3 Block Public Access settings.
- Revoke supported publicly accessible SSH/RDP security group ingress rules.

Remediation is deliberately restricted using resource opt-in tags (`CloudGuard:AutoRemediate=true`), Terraform-configured IAM allowlists and mode-specific permissions. Incomplete scans are not remediated. EC2 instances and EBS volumes are monitored, not automatically stopped or deleted.

The default operating mode is **MONITOR**.

## DevSecOps CI/CD pipeline

The Jenkins controller runs on a local machine, with an Ubuntu AWS EC2 agent for pipeline execution.

```mermaid
flowchart TD
    Git["GitHub repository"] --> Checkout["Jenkins checkout"]
    Checkout --> Validate["Terraform and Python validation"]
    Validate --> GL["Gitleaks"]
    Validate --> TV["Trivy"]
    Validate --> CK["Checkov"]
    Validate --> SQ["SonarQube"]
    GL --> Q["Quality Gate"]
    TV --> Q
    CK --> Q
    SQ --> Q
    Q --> Init["Terraform init and validate"]
    Init --> Plan["Terraform plan"]
    Plan --> Approval{"Manual approval"}
    Approval -->|Approved| Apply["Apply saved plan"]
    Approval -->|Aborted| Stop["No deployment"]
    Apply --> Smoke["Smoke testing"]
    Smoke --> Notify["Build status notification"]
```

| Tool | Responsibility |
| --- | --- |
| Gitleaks | Git history and secret scanning |
| Trivy | High/critical dependency vulnerabilities and secret scanning |
| Checkov | Terraform infrastructure security checks |
| SonarQube | Python static analysis and Quality Gate |
| Terraform | Repeatable infrastructure provisioning |
| Jenkins | Pipeline orchestration, credential binding, approval and smoke testing |

The security scans run in parallel. Failed checks or a failed Quality Gate prevent deployment. Terraform applies the saved, reviewed execution plan rather than generating a new one after approval.

## Technology stack

- **Application:** Python 3.12, Boto3
- **Cloud:** AWS Lambda, EC2, EBS, S3, IAM, EventBridge Scheduler, DynamoDB, SNS, CloudWatch, X-Ray
- **Infrastructure:** Terraform, S3 remote state and native state locking
- **CI/CD:** Jenkins, Git, GitHub, Ubuntu EC2 agent
- **Security:** Gitleaks, Trivy, Checkov, SonarQube
- **Local tooling:** uv, Bash, AWS CLI, jq

## Repository structure

```text
CloudGuard/
├── src/
│   ├── lambda_function.py
│   ├── monitoring/
│   ├── incidents/
│   ├── notifications/
│   ├── remediation/
│   └── observability/
├── infrastructure/
│   ├── backend.tf
│   ├── terraform.tf
│   ├── main.tf
│   ├── variables.tf
│   ├── outputs.tf
│   ├── iam.tf
│   ├── remediation.tf
│   ├── cloudwatch.tf
│   └── modules/
│       ├── iam/
│       ├── dynamodb/
│       ├── sns/
│       ├── lambda/
│       ├── scheduler/
│       └── cloudwatch/
├── scripts/
│   ├── validate.sh
│   ├── smoke-test.sh
│   ├── check-drift.sh
│   └── test-remediation.sh
├── Jenkinsfile
├── sonar-project.properties
├── pyproject.toml
├── uv.lock
└── README.md
```

## Getting started

### Prerequisites

- An AWS account and appropriately scoped AWS credentials.
- AWS CLI v2, Terraform 1.10+ (for S3 native locking), Python 3.12+, Bash and jq.
- Git and optionally uv for local Python development.
- An existing private S3 state bucket with versioning, encryption and public access blocked.

### 1. Clone the repository

```bash
git clone https://github.com/rahulholkar16/CloudGuard.git
cd CloudGuard
```

### 2. Configure AWS and Terraform

```bash
aws sts get-caller-identity
```

Review `infrastructure/backend.tf` and replace the existing backend bucket and state path with your own. Do not use another deployment's state.

Create a local variables file at `infrastructure/terraform.tfvars`:

```hcl
aws_region          = "ap-south-1"
project_name        = "cloudguard"
environment         = "dev"

remediation_mode    = "MONITOR"
scheduler_enabled   = false
schedule_expression = "rate(15 minutes)"

alert_emails = ["your-email@example.com"]

remediation_allowed_buckets         = []
remediation_allowed_security_groups = []
```

Keep private variables, credentials, plans and state files out of Git. Start with the scheduler disabled and enable it after checking deployment and costs.

### 3. Validate and deploy

```bash
chmod +x scripts/*.sh
terraform -chdir=infrastructure fmt -recursive
./scripts/validate.sh

mkdir -p infrastructure/build
terraform -chdir=infrastructure init
terraform -chdir=infrastructure plan -input=false -out=tfplan
```

Review every planned change before proceeding.

```bash
terraform -chdir=infrastructure apply -input=false tfplan
```

Confirm the SNS subscription from the email sent by AWS.

### 4. Configure Jenkins (optional automated deployment)

Install the required tools on the Jenkins agent, configure the agent label `dev`, and configure the AWS Credentials, Credentials Binding, SonarQube Scanner, Email Extension and Workspace Cleanup plugins.

Create the credentials referenced by the Jenkinsfile, or update the identifiers for your environment:

| Credential ID | Type / purpose |
| --- | --- |
| `aws_id` | AWS credentials for deployment and testing |
| `cloudguard-tfvars` | Secret file containing Terraform variables |
| `cloudguard-sonar-token` | Secret text containing a CloudGuard project analysis token |

Configure the SonarQube installation named `SonarQube`, the scanner tool named `sonar-scanner`, project key `cloudguard` and the Jenkins Quality Gate webhook. Review the email recipient and AWS region in the Jenkinsfile before running the pipeline.

## Testing

### Smoke test

After deploying in MONITOR mode:

```bash
./scripts/smoke-test.sh
```

The smoke test verifies Lambda invocation, completion without errors, all four monitoring services, incident processing, zero applied remediation actions, publication of ten custom metrics and successful audit processing.

### Manual detection test

In a development account, create an empty test S3 bucket and disable only its BlockPublicPolicy setting while retaining the other public access protections. Do not grant public access or upload sensitive objects.

Enable the scheduler through Terraform to test automated invocation, or invoke Lambda manually:

```bash
aws lambda invoke \
  --function-name cloudguard-dev-monitor \
  --region ap-south-1 \
  --cli-binary-format raw-in-base64-out \
  --payload '{}' response.json

jq '{status, incidents, remediation, errors}' response.json
```

Verify the S3 finding, incident state in DynamoDB and the SNS email. Repeat the scan to check notification deduplication. Restore the bucket's public access protections and verify incident resolution after a successful scan. Delete the test bucket afterwards.

### Additional test scripts

- `scripts/check-drift.sh`: checks for Terraform plan differences (exit code 2 indicates changes).
- `scripts/test-remediation.sh`: exercises controlled remediation using temporary test resources. Review the script, ensure the correct AWS account and variables are selected, and use an isolated development environment. It is separate from the Jenkins smoke test.

Use the same Terraform variables as the deployed environment for drift and integration tests.

### Observed development results

- Checkov: **30 passed, 0 failed, 9 documented exceptions**.
- SonarQube: analysis of 21 Python source files completed; Quality Gate returned OK.
- Gitleaks and Trivy: pipeline scans completed successfully with the configured scopes.
- Scheduled S3 detection, SNS email notification and remediation workflows were tested during development.

These are development test results, not a production security certification.

## Observability and security

CloudGuard publishes custom metrics for resource states, findings, incident activity, remediation outcomes and monitoring errors. CloudWatch alarms notify through SNS. Lambda uses seven-day log retention, X-Ray tracing and an SNS dead-letter target for asynchronous invocation failures.

The development configuration intentionally avoids customer-managed KMS key charges. DynamoDB, Lambda environment variables, CloudWatch Logs and Scheduler retain default service encryption. SNS message encryption at rest is deferred to preserve the current alarm delivery setup without a customer-managed key; do not publish confidential content to this topic.

Checkov exceptions also cover development log retention, Lambda VPC placement and code signing. Trivy scans dependencies and secrets; Checkov handles Terraform misconfigurations. The two scanners do not have identical rule coverage.

## Cost management

- Disable the scheduler when testing is complete.
- Delete temporary test resources.
- Review CloudWatch custom metrics, alarms, logs, dashboards, X-Ray and DynamoDB PITR usage.
- Set AWS Budgets alerts and review billing regularly.

This is a low-cost development design, not a guarantee of zero AWS charges.

To remove the CloudGuard deployment, first review a destroy plan using the same deployment variables:

```bash
terraform -chdir=infrastructure plan -destroy -out=destroy.tfplan
```

Only apply that plan if you intend to permanently remove the managed resources, including incident and audit data. Preserve the remote-state bucket and unrelated infrastructure.

## What I learned

I started with individual AWS monitoring scripts, then added incident tracking, controlled remediation and observability. Moving the infrastructure into reusable Terraform modules and integrating security scanners into Jenkins taught me how to handle IAM permissions, configuration errors, pipeline credentials, security findings and deployment verification.

## Future improvements

- Unit and integration test coverage in the CI pipeline.
- Dedicated production security configuration and encrypted SNS notifications.
- Stronger notification concurrency controls.
- Multi-account and multi-region monitoring.
- Improved reporting and automated drift checks in CI.

---

Built by **Rahul Pal** as a hands-on AWS and DevSecOps learning project.
