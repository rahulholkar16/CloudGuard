pipeline {
    agent {
        label 'dev'
    }

    options {
        timestamps()
        disableConcurrentBuilds()
        skipDefaultCheckout(true)
    }

    environment {
        AWS_REGION = 'ap-south-1'
        AWS_DEFAULT_REGION = 'ap-south-1'

        AWS_PAGER = ''

        TF_IN_AUTOMATION = 'true'
        TF_INPUT = 'false'

        INFRA_DIR = 'infrastructure'
        REPORT_DIR = 'reports'

        TF_PLAN_CHANGED = 'false'

        EMAIL_TO = 'dev.rahul.code@gmail.com'
    }

    stages {
        stage ('Checkout') {
            steps {
                checkout scm
            }
        }

        stage ('Code Validation') {
            steps {
                sh '''
                    chmod +x ./scripts/*.sh
                    ./scripts/validate.sh
                '''
            }
        }

        stage ('Security Scan') {
            parallel {
                stage ('Gitleaks Scan') {
                    steps {
                        sh 'gitleaks detect --source . --report-path=gitleaks-report.json --report-format=json'
                    }
                }

                stage ('Trivy Scan') {
                    steps {
                        sh 'trivy fs --scanners vuln,secret --severity HIGH,CRITICAL --exit-code 1 --skip-dirs infrastructure/.terraform --skip-dirs infrastructure/build --skip-dirs .venv --skip-dirs reports --format json --output trivy-report.json .'
                    }
                }

                stage ('Checkov') {
                    steps {
                        sh '''
                            export PATH="$HOME/.local/bin:$PATH"
                            checkov --directory "$INFRA_DIR" --framework terraform --skip-path "$INFRA_DIR/.terraform" --output cli
                        '''
                    }
                }

                stage ('Sonar-Qube Scan') {
                    steps {
                        script {
                            def scannerHome = tool 'sonar-scanner'
                            withSonarQubeEnv (
                                installationName: 'SonarQube',
                                credentialsId: 'cloudguard-sonar-token'
                            ) {
                                sh "${scannerHome}/bin/sonar-scanner"
                            }
                        }
                    }
                }
            }
        }

        stage ('Quality Gate') {
            steps {
                timeout(time: 10, unit: 'MINUTES') {
                    waitForQualityGate abortPipeline: true
                }
            }
        }

        stage ('Teraform Init') {
            steps {
                withCredentials([
                    [
                        $class: 'AmazonWebServicesCredentialsBinding',
                        credentialsId: 'aws_id'
                    ],

                    file(
                        credentialsId: 'cloudguard-tfvars',
                        variable: 'TFVARS_FILE'
                    )
                ]) {
                    sh '''
                        terraform -chdir="$INFRA_DIR" init -input=false
                        terraform -chdir="$INFRA_DIR" validate
                    '''
                }
            }
        }

        stage ('Terraform Plan') {
            steps {
                withCredentials([
                    [
                        $class: 'AmazonWebServicesCredentialsBinding',
                        credentialsId: 'aws_id'
                    ],

                    file(
                        credentialsId: 'cloudguard-tfvars',
                        variable: 'TFVARS_FILE'
                    )
                ]) {
                    sh '''
                        terraform -chdir="$INFRA_DIR" plan -input=false -var-file="$TFVARS_FILE" -out=tfplan
                    '''
                }
            }
        }

        stage ('Deployment Approvel') {
            steps {
                timeout (time: 30, unit: 'MINUTES') {
                    input (
                        message: 'Review Terraform plan. Deploy CloudGuard?',
                        ok: 'Deploy'
                    )
                }
            }
        }

        stage ('Terraform Apply') {
            steps {
                withCredentials([
                    [
                        $class: 'AmazonWebServicesCredentialsBinding',
                        credentialsId: 'aws_id'
                    ],

                    file(
                        credentialsId: 'cloudguard-tfvars',
                        variable: 'TFVARS_FILE'
                    )
                ]) {
                    sh '''
                        set -x
                        terraform -chdir="$INFRA_DIR" apply -input=false tfplan
                    '''
                }
            }
        }

        stage ('Smoke Testing') {
            steps {
                withCredentials([
                    [
                        $class: 'AmazonWebServicesCredentialsBinding',
                        credentialsId: 'aws_id'
                    ]
                ]) {
                    sh '''
                        set +x
                        ./scripts/smoke-test.sh
                    '''
                }
            }
        }
    }

    post {
        always {

            archiveArtifacts(
                artifacts: 'reports/*.json',
                allowEmptyArchive: true
            )

            sh '''
                rm -f infrastructure/tfplan
            '''
        }

        success {
            echo 'CloudGuard pipeline completed successfully.'

            emailext(
                to: "${env.EMAIL_TO}",
                subject: "SUCCESS: CloudGuard #${env.BUILD_NUMBER}",
                body: """
                    CloudGuard pipeline completed successfully.

                    Job: ${env.JOB_NAME}
                    Build: ${env.BUILD_NUMBER}
                    URL: ${env.BUILD_URL}
                """
            )
        }

        failure {
            echo 'CloudGuard pipeline failed.'

            emailext(
                to: "${env.EMAIL_TO}",
                subject: "FAILED: CloudGuard #${env.BUILD_NUMBER}",
                body: """
                    CloudGuard pipeline failed.

                    Job: ${env.JOB_NAME}
                    Build: ${env.BUILD_NUMBER}
                    URL: ${env.BUILD_URL}

                    Review Jenkins console output.
                """
            )
        }

        // cleanup {
        //     cleanWs()
        // }
    }
}