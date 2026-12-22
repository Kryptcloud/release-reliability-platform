output "cluster_name" {
  description = "EKS cluster name."
  value       = aws_eks_cluster.main.name
}

output "cluster_endpoint" {
  description = "EKS API server endpoint."
  value       = aws_eks_cluster.main.endpoint
}

output "cluster_version" {
  description = "Kubernetes version of the EKS control plane."
  value       = aws_eks_cluster.main.version
}

output "vpc_id" {
  description = "VPC ID."
  value       = aws_vpc.main.id
}

output "ecr_repository_url" {
  description = "ECR repository URL for the workload image."
  value       = aws_ecr_repository.app.repository_url
}

output "app_irsa_role_arn" {
  description = "IRSA role ARN to annotate on the app ServiceAccount (eks.amazonaws.com/role-arn)."
  value       = aws_iam_role.app_irsa.arn
}

output "kubeconfig_command" {
  description = "Command to point kubectl at this cluster after apply."
  value       = "aws eks update-kubeconfig --name ${aws_eks_cluster.main.name} --region ${var.aws_region}"
}
