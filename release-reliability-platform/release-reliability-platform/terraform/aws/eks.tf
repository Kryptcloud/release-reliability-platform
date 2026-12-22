# EKS cluster + one managed node group.
#
# Cost honesty: the control plane is ~$73/month, nodes are on top, and
# NAT gateways are extra again. This code is validated in CI on every
# push but is NOT applied by this project - see README.md in this folder
# before running `terraform apply` anywhere near a real account.

locals {
  # Without NAT, private-subnet nodes cannot pull images or reach AWS
  # APIs, so nodes go in public subnets. With NAT on, nodes go private.
  node_subnet_ids = var.enable_nat_gateway ? aws_subnet.private[*].id : aws_subnet.public[*].id
}

resource "aws_kms_key" "eks_secrets" {
  description             = "${local.name} EKS secrets encryption"
  enable_key_rotation     = true
  deletion_window_in_days = 7
}

resource "aws_security_group" "cluster_additional" {
  name        = "${local.name}-eks-cluster-additional"
  description = "Additional security group for the EKS control plane ENIs"
  vpc_id      = aws_vpc.main.id

  egress {
    description = "Allow all outbound from control plane ENIs"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${local.name}-eks-cluster-additional"
  }
}

resource "aws_eks_cluster" "main" {
  name     = local.name
  version  = var.cluster_version
  role_arn = aws_iam_role.cluster.arn

  vpc_config {
    subnet_ids              = concat(aws_subnet.public[*].id, aws_subnet.private[*].id)
    security_group_ids      = [aws_security_group.cluster_additional.id]
    endpoint_private_access = true
    endpoint_public_access  = true
    public_access_cidrs     = var.cluster_endpoint_public_access_cidrs
  }

  # Control-plane logs to CloudWatch: api, audit, authenticator.
  # The first place you look when "kubectl works for me but not for CI".
  enabled_cluster_log_types = ["api", "audit", "authenticator"]

  encryption_config {
    provider {
      key_arn = aws_kms_key.eks_secrets.arn
    }
    resources = ["secrets"]
  }

  depends_on = [
    aws_iam_role_policy_attachment.cluster_policy,
  ]
}

resource "aws_eks_node_group" "main" {
  cluster_name    = aws_eks_cluster.main.name
  node_group_name = "${local.name}-nodes"
  node_role_arn   = aws_iam_role.node.arn
  subnet_ids      = local.node_subnet_ids

  instance_types = var.node_instance_types
  ami_type       = "AL2023_x86_64_STANDARD"
  disk_size      = var.node_disk_size_gb
  capacity_type  = "ON_DEMAND"

  scaling_config {
    desired_size = var.node_desired_size
    min_size     = var.node_min_size
    max_size     = var.node_max_size
  }

  update_config {
    # One node at a time during upgrades; combined with the PDB in
    # k8s/base, the workload stays up through node replacement.
    max_unavailable = 1
  }

  labels = {
    role = "general"
  }

  depends_on = [
    aws_iam_role_policy_attachment.node_worker,
    aws_iam_role_policy_attachment.node_cni,
    aws_iam_role_policy_attachment.node_ecr_read,
  ]

  lifecycle {
    # Let the cluster autoscaler / manual scaling own desired_size
    # after creation instead of fighting it on every apply.
    ignore_changes = [scaling_config[0].desired_size]
  }
}
