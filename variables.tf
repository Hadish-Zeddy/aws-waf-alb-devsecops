variable "aws_region" {
  description = "AWS region for all resources."
  type        = string
  default     = "eu-west-1"
}

variable "project_name" {
  description = "Short name used to tag and name resources."
  type        = string
  default     = "cloudsec-lab"
}

variable "vpc_cidr" {
  type    = string
  default = "10.0.0.0/16"
}

variable "instance_type" {
  description = "Choose an instance type available in your selected region."
  type        = string
  default     = "t3.micro"
}

variable "key_name" {
  description = "Optional EC2 key pair name. Leave blank to use SSM instead."
  type        = string
  default     = ""
}

variable "enable_nat_gateway" {
  description = "Creates one NAT Gateway so private instances can download OS packages. NAT Gateways incur hourly and data processing charges."
  type        = bool
  default     = true
}

variable "allowed_http_cidrs" {
  description = "CIDR ranges allowed to reach the public ALB."
  type        = list(string)
  default     = ["0.0.0.0/0"]
}
