# Public Subnets Module
# Creates public subnets across specified availability zones

variable "vpc_id" {
  description = "VPC ID"
  type        = string
}

variable "cidr_block" {
  description = "VPC CIDR block (used for subnet CIDR calculation)"
  type        = string
}

variable "azs" {
  description = "List of availability zones"
  type        = list(string)
  default     = ["us-east-1a", "us-east-1b", "us-east-1c"]
}

# Calculate CIDR for each subnet ( /24 each, starting from .0)
resource "aws_subnet" "public" {
  count             = length(var.azs)
  vpc_id            = var.vpc_id
  cidr_block        = cidrsubnet(var.cidr_block, 8, count.index)
  availability_zone = element(var.azs, count.index)
  map_public_ip_on_launch = true

  tags = {
    Name        = "sre-ai-public-${element(var.azs, count.index)}"
    Environment = var.environment
    "kubernetes.io/role/elb" = "1"
  }
}

output "public_subnet_ids" {
  description = "Public subnet IDs"
  value       = aws_subnet.public.*.id
}