###############################################################################
# Primary outputs (id + arn)
#
# NOTE: no tags_all output — aws_iam_group is not taggable. This is the
# documented exception to the universal-tags standard (see SCOPE.md).
###############################################################################

output "id" {
 description = "The IAM group id (the group name)."
 value = aws_iam_group.this.id
}

output "arn" {
 description = <<EOT
The ARN of the IAM group (cross-resource reference type:
arn:aws:iam::<account>:group/<path><name>, no region segment — IAM is global).
Consumed by policy Resource references.
EOT
 value = aws_iam_group.this.arn
}

output "name" {
 description = "The name of the IAM group. Consumed by membership references."
 value = aws_iam_group.this.name
}

output "unique_id" {
 description = "Stable and unique string identifying the group (AGPA...). Useful in audit and policy conditions."
 value = aws_iam_group.this.unique_id
}

output "path" {
 description = "The IAM path of the group."
 value = aws_iam_group.this.path
}

###############################################################################
# Attached permissions
###############################################################################

output "inline_policy_names" {
 description = "Names of the inline policies managed on this group (the inline_policies map keys)."
 value = keys(aws_iam_group_policy.this)
}

output "attached_managed_policy_arns" {
 description = "Set of managed-policy ARNs attached to this group."
 value = toset([for a in aws_iam_group_policy_attachment.this: a.policy_arn])
}

###############################################################################
# Membership
###############################################################################

output "members" {
 description = <<EOT
The group's user roster (the authoritative membership set). Empty when membership
is unmanaged (members = null) or the group is authoritatively empty.
EOT
 value = try(aws_iam_group_membership.this["this"].users, [])
}
