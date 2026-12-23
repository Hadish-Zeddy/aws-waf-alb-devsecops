# AWS WAF + ALB DevSecOps Project

## Pipeline

Jenkins -> Terraform fmt/validate -> Trivy -> SonarQube Quality Gate -> Terraform Plan -> Manual Approval -> Terraform Apply -> AWS WAF + ALB

Prometheus scrapes a CloudWatch exporter and Grafana visualizes the exported AWS metrics.

## 1. Jenkins agent prerequisites

Install Git, Terraform 1.6+, Trivy, AWS CLI v2 and SonarScanner CLI on the Jenkins agent.
Install Jenkins plugins: Pipeline, Git, SonarQube Scanner, Credentials Binding and Workspace Cleanup.

Do not run untrusted pull-request builds on agents that have AWS deployment credentials.

## 2. Jenkins configuration

### SonarQube
1. Start the services in section 3.
2. In Manage Jenkins -> System -> SonarQube installations, add an installation named exactly `SonarQube`.
3. Add a SonarQube token credential.
4. Configure the SonarQube webhook to `https://<jenkins-host>/sonarqube-webhook/`.

### AWS
Create an AWS Credentials entry in Jenkins with ID `aws-terraform-deploy`, or preferably attach a narrowly scoped IAM role to the Jenkins agent. Grant only the permissions needed for this lab. Avoid long-lived access keys where possible.

### Pipeline job
Create a Pipeline job using Pipeline script from SCM and point it at this repository. The Jenkinsfile defaults to plan-only. Enable `DEPLOY_INFRASTRUCTURE` to run the manual approval gate and apply.

## 3. Start SonarQube and monitoring

```bash
cp .env.example .env
# Edit .env; set strong, unique passwords.
docker compose up -d
docker compose ps
```

Endpoints (keep them private; do not expose these ports to the public internet):
- SonarQube: http://<host>:9000
- Prometheus: http://<host>:9090
- Grafana: http://<host>:3000

For SonarQube on Linux, set the required host kernel setting documented by SonarSource if Elasticsearch refuses to start. Use a supported Docker host with adequate memory.

## 4. CloudWatch exporter permissions and metrics

The exporter needs read-only CloudWatch permissions such as `cloudwatch:ListMetrics` and `cloudwatch:GetMetricStatistics`. Supply credentials using an attached role or standard AWS credential chain; never add access keys to Compose or Git.

The starter exporter config requests ALB metrics (request count, target latency, 5xx, healthy/unhealthy hosts) and WAF metrics (allowed, blocked, counted requests). CloudWatch dimension combinations can vary by metric and resource. Verify the exact dimensions in CloudWatch and adjust the exporter config for your Web ACL and ALB. Check exporter logs and Prometheus Targets before building dashboards.

## 5. Quality gates

Trivy fails the build for HIGH or CRITICAL filesystem findings in its vulnerability, misconfiguration and secret scanners. Review findings and use a documented exception process; do not suppress findings without justification.

Configure a Quality Gate in SonarQube. Jenkins waits for the webhook result and stops if the gate fails.

## 6. Deploy and test

Follow the Terraform project README. The stack creates an ALB, WAF, EC2, public IPv4 and by default a NAT Gateway, all of which can incur charges. Change the region consistently in Terraform and exporter config.

Test the ALB:

```bash
terraform output -raw alb_url
curl -i "$(terraform output -raw alb_url)"
```

Inspect WAF sampled requests and CloudWatch metrics after sending test traffic to your own lab.

## 7. Production hardening

- Add ACM certificate, HTTPS listener and HTTP-to-HTTPS redirect.
- Use remote Terraform state with encryption and state locking.
- Add Checkov or tfsec for Terraform policy checks.
- Add container image and dependency scanning for application artifacts.
- Enable WAF logging, retention and alerting.
- Restrict Jenkins, SonarQube, Prometheus and Grafana to private access/VPN.
- Use pinned image versions, TLS and secrets management.
- Consider an Auto Scaling Group for the web tier.

## 8. Cleanup

```bash
terraform destroy
docker compose down
```

`docker compose down -v` also removes monitoring and SonarQube data volumes.


## HTTPS, security scanning and monitoring enhancements

### HTTPS with ACM
1. Request or import an ACM certificate in the **same AWS region** as the ALB.
2. Validate the certificate using DNS validation and wait until it is `ISSUED`.
3. Set `acm_certificate_arn` in `terraform.tfvars`. Terraform creates the HTTPS listener on 443 and changes port 80 to an HTTP 301 redirect. Without a certificate ARN, the lab retains HTTP so it can be tested immediately. For a production hostname, create an alias A/AAAA record to the ALB DNS name in Route 53.
4. Restrict `allowed_http_cidrs` to trusted client networks where practical. The same CIDR list controls both HTTP and HTTPS ingress.

### Security scanning
- Jenkins: Trivy filesystem vulnerability/misconfiguration/secret scan, Checkov Terraform policy scan, Gitleaks secret scan, SonarQube analysis and Quality Gate. Install `terraform`, `trivy`, `checkov`, `gitleaks`, `aws`, and `sonar-scanner` on the Jenkins agent. Configure the `SonarQube` server and webhook, and the `aws-terraform-deploy` credential/role.

- Never commit `.env`, Terraform state, plan files, credentials, or private keys. Use short-lived IAM roles/OIDC where possible; do not expose deploy credentials to untrusted pull-request jobs.

### AWS monitoring and logs
- ALB access logs are delivered to a private, encrypted S3 bucket and expire after 90 days.
- WAF logs are sent to a CloudWatch Log Group with 30-day retention.
- CloudWatch alarms notify an SNS topic for ALB 5xx responses and unhealthy targets. Set `alarm_email` and confirm the SNS subscription email to receive notifications.
- Prometheus scrapes the CloudWatch exporter; Grafana is available at `http://localhost:3000` after `docker compose up -d`. SonarQube and Prometheus are also bound to localhost.
- The CloudWatch exporter needs read-only CloudWatch permissions via the host/instance role or standard AWS credential chain. Verify metric dimensions and exporter output for your deployed ALB/WAF before relying on dashboards.

### Cost and operational notes
ACM public certificates are generally free, but ALB hours/LCUs, WAF, NAT Gateway, S3 requests/storage, CloudWatch Logs/metrics, SNS, EC2 and public IPv4 can incur charges. ALB access logs and WAF logs can contain request metadata; set retention and access policies to meet your privacy requirements. Run `terraform destroy` after the lab.
