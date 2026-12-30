# VPC Module
# Creates a VPC with public and private subnets across availability zones

variable "name" {
  description = "Name prefix for resources"
  type        = string
}

variable "cidr_block" {
  description = "CIDR block for the VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "environment" {
  description = "Environment name (dev, staging, prod)"
  type        = string
}

# VPC Resource
resource "aws_vpc" "main" {
  count             = 1
  cidr_block        = var.cidr_block
  enable_dns_hostnames = true
  tags = {
    Name        = "${var.name}-vpc"
    Environment = var.environment
  }
}

# Internet Gateway
resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.main[0].id
  tags = {
    Name        = "${var.name}-igw"
    Environment = var.environment
  }
}

# Public Route Table
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main[0].id
  tags = {
    Name        = "${var.name}-public-rt"
    Environment = var.environment
  }
}

# Public Route
resource "aws_route" "public" {
  route_table_id         = aws_route_table.public[0].id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.igw[0].id
}

# Associate public route table with public subnets
resource "aws_subnet_route_table_association" "public" {
  count             = length(var.azs)
  subnet_id         = element(var.azs, count.index)
  route_table_id    = aws_route_table.public[0].id
}

# Private Route Table
resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main[0].id
  tags = {
    Name        = "${var.name}-private-rt"
    Environment = var.environment
  }
}

# Outputs
output "vpc_id" {
  description = "VPC ID"
  value       = aws_vpc.main[0].id
}

output "public_subnet_ids" {
  description = "Public subnet IDs"
  value       = []
}

output "private_subnet_ids" {
  description = "Private subnet IDs"
  value       = []
}