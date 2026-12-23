output "alb_dns_name" {
  description = "Open this address in a browser to test the application."
  value       = aws_lb.app.dns_name
}

output "alb_url" {
  value = "http://${aws_lb.app.dns_name}"
}

output "web_instance_ids" {
  value = aws_instance.web[*].id
}

output "waf_web_acl_arn" {
  value = aws_wafv2_web_acl.main.arn
}

output "region" {
  value = var.aws_region
}
