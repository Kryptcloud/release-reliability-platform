variable "project_name" {
  description = "Name prefix for all resources."
  type        = string
  default     = "release-reliability"
}

variable "environment" {
  description = "Environment name (dev, staging, prod). Used in names and tags."
  type        = string
  default     = "dev"

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "environment must be one of: dev, staging, prod."
  }
}

variable "aws_region" {
  description = "AWS region. eu-west-1 is a sensible default from Nigeria (latency + EKS availability)."
  type        = string
  default     = "eu-west-1"
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC."
  type        = string
  default     = "10.20.0.0/16"
}

variable "az_count" {
  description = "Number of availability zones for subnets (EKS needs at least 2)."
  type        = number
  default     = 2

  validation {
    condition     = var.az_count >= 2 && var.az_count <= 3
    error_message = "az_count must be 2 or 3."
  }
}

variable "enable_nat_gateway" {
  description = <<-EOT
    Create NAT gateways so nodes can run in private subnets.
    Default false because a NAT gateway costs ~$32/month each even when
    idle. With NAT off, nodes run in public subnets (still behind security
    groups, no inbound except via the load balancer). Turn this on for
    any real production workload.
  EOT
  type        = bool
  default     = false
}

variable "single_nat_gateway" {
  description = "Use one shared NAT gateway instead of one per AZ (cheaper, less resilient). Only relevant when enable_nat_gateway is true."
  type        = bool
  default     = true
}

variable "cluster_version" {
  description = "Kubernetes version for the EKS control plane."
  type        = string
  default     = "1.30"
}

variable "cluster_endpoint_public_access_cidrs" {
  description = <<-EOT
    CIDRs allowed to reach the EKS public API endpoint.
    The default is open so a first apply from a home connection works;
    restrict this to your IP/VPN before running anything real.
  EOT
  type        = list(string)
  default     = ["0.0.0.0/0"]
}

variable "node_instance_types" {
  description = "Instance types for the managed node group."
  type        = list(string)
  default     = ["t3.medium"]
}

variable "node_desired_size" {
  description = "Desired number of worker nodes."
  type        = number
  default     = 2
}

variable "node_min_size" {
  description = "Minimum number of worker nodes."
  type        = number
  default     = 1
}

variable "node_max_size" {
  description = "Maximum number of worker nodes."
  type        = number
  default     = 4
}

variable "node_disk_size_gb" {
  description = "EBS volume size per node in GB."
  type        = number
  default     = 20
}

variable "ecr_image_retention_count" {
  description = "How many images to keep in ECR before the lifecycle policy expires old ones."
  type        = number
  default     = 20
}
