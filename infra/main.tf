terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }

  backend "s3" {
    bucket = "sre-ai-infra-tfstate"
    key    = "terraform/state"
    region = "us-east-1"
    dynamodb_table = "sre-ai-infra-tfstate-lock"
    encrypt        = true
  }
}

provider "aws" {
  region = var.region
}

# Input variables
variable "region" {
  description = "AWS region"
  default     = "us-east-1"
}

variable "environment" {
  description = "Environment name (dev, staging, prod)"
  type        = string
  default     = "dev"
}

# VPC Module
module "vpc" {
  source = "./infra/modules/vpc"

  name        = "sre-ai-${var.environment}"
  cidr_block  = "10.0.0.0/16"
  environment = var.environment
}

# Public Subnets
module "public_subnets" {
  source  = "./infra/modules/public-subnets"
  vpc_id  = module.vpc.vpc_id
  cidr_blocks = [module.vpc.cidr_block]
  azs       = ["us-east-1a", "us-east-1b", "us-east-1c"]
}

# Private Subnets
module "private_subnets" {
  source  = "./infra/modules/private-subnets"
  vpc_id  = module.vpc.vpc_id
  cidr_blocks = [module.vpc.cidr_block]
  azs       = ["us-east-1a", "us-east-1b", "us-east-1c"]
}

# IAM Role for EC2 instances
resource "aws_iam_role" "ec2_role" {
  name = "sre-ai-ec2-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "ec2.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
}

# EC2 Instance for Kubernetes nodes
resource "aws_ec2_instance" "worker" {
  count             = 3
  ami               = data.aws_ami.amazon_linux.id
  instance_type     = "t3.medium"
  subnet_id         = module.private_subnets.private_subnet_ids[0]
  vpc_security_group_ids = [module.vpc.security_group_id]
  iam_instance_profile = aws_iam_instance_profile.ec2_profile.name

  tags = {
    Name        = "sre-ai-worker-${count.index}"
    Environment = var.environment
  }
}

data "aws_ami" "amazon_linux" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["amzn2-ami-hvm-*-x86_64-gp2"]
  }
}

# IAM Instance Profile
resource "aws_iam_instance_profile" "ec2_profile" {
  name = "sre-ai-ec2-profile"
  role = aws_iam_role.ec2_role.name
}

# Outputs
output "vpc_id" {
  description = "VPC ID"
  value       = module.vpc.vpc_id
}

output "private_subnet_ids" {
  description = "Private subnet IDs"
  value       = module.private_subnets.private_subnet_ids
}

output "public_subnet_ids" {
  description = "Public subnet IDs"
  value       = module.public_subnets.public_subnet_ids
}