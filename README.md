# AWS WAF + Application Load Balancer + Apache (Terraform)

A hands-on cloud security lab that deploys:
- A VPC across two Availability Zones
- Public subnets for an internet-facing Application Load Balancer
- Private subnets for two Ubuntu 24.04 Apache EC2 instances
- A target group with HTTP health checks
- Security groups that allow web traffic to EC2 only from the ALB
- An AWS WAFv2 Regional Web ACL associated with the ALB
- AWS-managed Common Rule Set, SQLi, and Known Bad Inputs protections
- Systems Manager (SSM) instance role for management without opening SSH
- Encrypted EC2 root volumes and IMDSv2 enforcement

## Architecture

Internet -> AWS WAF -> Application Load Balancer -> Target Group -> Apache EC2 instances

The ALB is public. The EC2 instances have no public IPs and are placed in private subnets.

## Prerequisites

1. An AWS account with permissions to create VPC, EC2, IAM, ELBv2, WAFv2, and CloudWatch resources.
2. AWS CLI configured with credentials (`aws configure` or an AWS SSO profile).
3. Terraform 1.6+ installed.

Check your identity before deployment:

```bash
aws sts get-caller-identity
terraform version
```

## Deploy

```bash
git clone <YOUR-REPOSITORY-URL>
cd aws-waf-alb-terraform

cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars and choose your AWS region.

terraform init
terraform fmt -recursive
terraform validate
terraform plan
terraform apply
```

Type `yes` when Terraform asks for confirmation. When deployment completes, open the `alb_url` output:

```bash
terraform output -raw alb_url
```

Refresh the page several times. The response should show either Apache server 1 or Apache server 2.

## Test WAF

A normal request should be allowed:

```bash
curl -i "$(terraform output -raw alb_url)"
```

A basic SQLi test string can be sent to the ALB:

```bash
curl -i --get \
  --data-urlencode "id=1 UNION SELECT password" \
  "$(terraform output -raw alb_url)"
```

The managed SQLi rules may block the request. Rule matching depends on the request and managed rule version. Check AWS WAF -> Web ACL -> Sampled requests and CloudWatch metrics to confirm the result.

Only test this lab and systems for which you have authorization. Do not use real customer data or run aggressive scans against third-party services.

## Access instances

The instances use the `AmazonSSMManagedInstanceCore` policy. With NAT enabled and SSM Agent available on the Ubuntu AMI, use Systems Manager Session Manager from the EC2 console or:

```bash
aws ssm start-session --target <INSTANCE_ID> --region <AWS_REGION>
```

No inbound SSH rule is created. Ensure the IAM principal running the command has the relevant SSM permissions.

## Cost and lab safety

**This deployment can incur AWS charges.** The largest likely fixed networking cost is the NAT Gateway, which is billed hourly and for data processed. The ALB, public IPv4 addresses, EC2 instances, WAF Web ACL/rules, and data transfer may also incur charges. Check current pricing for your region before applying.

For a short lab, deploy only while needed and destroy it afterwards. Setting `enable_nat_gateway = false` reduces NAT costs but private instances will not have internet access to download Apache packages; deployment will therefore not complete successfully unless you provide another egress path or prebuilt AMI.

The ALB listener is HTTP-only for this learning lab. For production, configure an ACM certificate, an HTTPS listener on port 443, and redirect HTTP to HTTPS. Also review WAF managed-rule false positives before production use.

## Clean up

Destroy all resources created by this project:

```bash
terraform destroy
```

Confirm with `yes`. Check the AWS console afterwards for any resources you created separately.

## Suggested extensions

- Add HTTPS with AWS Certificate Manager.
- Add an Auto Scaling Group instead of fixed EC2 instances.
- Add WAF rate-based rules.
- Send WAF logs to a protected S3 bucket or CloudWatch Logs.
- Add CloudWatch alarms for ALB 5xx responses and WAF blocks.
- Add CI checks with `terraform fmt`, `terraform validate`, Checkov/tfsec, and Trivy config scanning.


See [README-DEVSECOPS.md](README-DEVSECOPS.md) for Jenkins, SonarQube, Trivy, Prometheus and Grafana setup.
