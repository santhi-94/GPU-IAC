output "role_arns" {
  description = "IAM role ARNs indexed by Kubernetes namespace."
  value       = { for namespace, role in aws_iam_role.workload_identity : namespace => role.arn }
}

output "service_account_annotations" {
  description = "Annotations to apply to the Kubernetes service account in each namespace."
  value = {
    for namespace, role in aws_iam_role.workload_identity :
    namespace => { "eks.amazonaws.com/role-arn" = role.arn }
  }
}
