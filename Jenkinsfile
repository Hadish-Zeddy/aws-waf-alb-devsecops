pipeline {
  agent any
  options { timestamps(); disableConcurrentBuilds(); timeout(time: 45, unit: 'MINUTES') }

  parameters {
    booleanParam(name: 'DEPLOY_INFRASTRUCTURE', defaultValue: false,
      description: 'Enable deployment after the manual approval gate.')
  }

  environment {
    TF_IN_AUTOMATION = 'true'
    TF_INPUT = 'false'
    SONAR_PROJECT_KEY = 'aws-waf-alb-devsecops'
  }

  stages {
    stage('Checkout') {
      steps { checkout scm }
    }

    stage('Tool Versions') {
      steps {
        sh 'terraform version && trivy --version && aws --version'
      }
    }

    stage('Terraform Format and Validate') {
      steps {
        sh '''
          set -eu
          terraform fmt -check -recursive
          terraform init -backend=false
          terraform validate
        '''
      }
    }

    stage('Trivy Filesystem Security Scan') {
      steps {
        sh '''
          set -eu
          mkdir -p reports
          trivy fs --scanners vuln,misconfig,secret --severity HIGH,CRITICAL \
            --exit-code 1 --format table --output reports/trivy-fs.txt .
        '''
      }
      post { always { archiveArtifacts artifacts: 'reports/**', allowEmptyArchive: true } }
    }

    stage('SonarQube Analysis') {
      steps {
        withSonarQubeEnv('SonarQube') {
          sh '''
            sonar-scanner \
              -Dsonar.projectKey="${SONAR_PROJECT_KEY}" \
              -Dsonar.projectName="AWS WAF ALB DevSecOps" \
              -Dsonar.sources=. \
              -Dsonar.exclusions=".terraform/**,reports/**,**/*.tfstate,**/*.tfstate.backup"
          '''
        }
      }
    }

    stage('SonarQube Quality Gate') {
      steps {
        timeout(time: 10, unit: 'MINUTES') {
          waitForQualityGate abortPipeline: true
        }
      }
    }

    stage('Terraform Plan') {
      steps {
        withCredentials([[$class: 'AmazonWebServicesCredentialsBinding',
          credentialsId: 'aws-terraform-deploy']]) {
          sh '''
            set -eu
            terraform init
            terraform plan -out=tfplan
            mkdir -p reports
            terraform show -no-color tfplan > reports/terraform-plan.txt
          '''
        }
      }
      post { always { archiveArtifacts artifacts: 'reports/terraform-plan.txt', allowEmptyArchive: true } }
    }

    stage('Deployment Approval') {
      when { expression { return params.DEPLOY_INFRASTRUCTURE } }
      steps {
        input message: 'Approve AWS WAF + ALB infrastructure deployment?', ok: 'Deploy'
      }
    }

    stage('Terraform Apply') {
      when { expression { return params.DEPLOY_INFRASTRUCTURE } }
      steps {
        withCredentials([[$class: 'AmazonWebServicesCredentialsBinding',
          credentialsId: 'aws-terraform-deploy']]) {
          sh 'terraform apply -auto-approve tfplan'
        }
      }
    }
  }

  post { always { cleanWs(deleteDirs: true, notFailBuild: true) } }
}
