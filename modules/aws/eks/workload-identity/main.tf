locals {
  namespaces = toset([
    for namespace in var.namespaces : trimspace(namespace)
    if trimspace(namespace) != ""
  ])
  oidc_issuer_hostpath = trimprefix(var.oidc_issuer_url, "https://")
  policy_attachments = {
    for pair in setproduct(tolist(local.namespaces), var.policy_arns) :
    "${pair[0]}|${pair[1]}" => {
      namespace  = pair[0]
      policy_arn = pair[1]
    }
  }
}

resource "aws_iam_role" "workload_identity" {
  for_each = local.namespaces

  name = "${var.role_name_prefix}-${each.key}"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Principal = {
        Federated = var.oidc_provider_arn
      }
      Action = "sts:AssumeRoleWithWebIdentity"
      Condition = {
        StringEquals = {
          "${local.oidc_issuer_hostpath}:aud" = "sts.amazonaws.com"
          "${local.oidc_issuer_hostpath}:sub" = "system:serviceaccount:${each.key}:${var.kubernetes_service_account}"
        }
      }
    }]
  })
}

resource "aws_iam_role_policy_attachment" "workload_identity" {
  for_each = local.policy_attachments

  role       = aws_iam_role.workload_identity[each.value.namespace].name
  policy_arn = each.value.policy_arn
}
