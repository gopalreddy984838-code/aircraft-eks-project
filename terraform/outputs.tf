output "cluster_name" {
  value = module.eks.cluster_name
}

output "ecr_repository_url" {
  value = aws_ecr_repository.aircraft_management.repository_url
}

output "github_role_arn" {
  value = aws_iam_role.github_actions.arn
}

output "region" {
  value = var.aws_region
}
