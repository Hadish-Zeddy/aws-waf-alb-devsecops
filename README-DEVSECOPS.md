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
