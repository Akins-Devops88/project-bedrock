output "region" {
  description = "AWS deployment region"
  value       = var.aws_region
}

output "cluster_name" {
  description = "EKS cluster name"
  value       = aws_eks_cluster.main.name
}

output "cluster_endpoint" {
  description = "EKS cluster API endpoint"
  value       = aws_eks_cluster.main.endpoint
}

output "vpc_id" {
  description = "Project VPC ID"
  value       = aws_vpc.main.id
}

output "ecr_repository_prefix" {
  description = "ECR repository prefix for all application services"
  value = format(
    "%s.dkr.ecr.%s.amazonaws.com/project-bedrock",
    data.aws_caller_identity.current.account_id,
    var.aws_region
  )
}

output "redis_endpoint" {
  description = "ElastiCache Redis endpoint"
  value       = aws_elasticache_cluster.redis.cache_nodes[0].address
}

output "redis_secret_name" {
  description = "Secrets Manager Redis secret name"
  value       = aws_secretsmanager_secret.redis.name
}

output "github_actions_role_arn" {
  description = "GitHub Actions OIDC IAM role ARN"
  value       = aws_iam_role.github_actions.arn
}
