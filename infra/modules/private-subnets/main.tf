# Private Subnets Module
# Creates private subnets across specified availability zones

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

# Create private subnets (no map_public_ip_on_launch)
resource "aws_subnet" "private" {
  count             = length(var.azs)
  vpc_id            = var.vpc_id
  cidr_block        = cidrsubnet(var.cidr_block, 8, count.index)
  availability_zone = element(var.azs, count.index)
  map_public_ip_on_launch = false

  tags = {
    Name        = "sre-ai-private-${element(var.azs, count.index)}"
    Environment = var.environment
  }
}

output "private_subnet_ids" {
  description = "Private subnet IDs"
  value       = aws_subnet.private.*.id
}