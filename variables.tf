###############################################################################
# Identity
#
# NOTE: aws_iam_group has NO tags argument (IAM groups are not taggable), so
# this module deliberately exposes no `tags` variable and emits no `tags_all`.
# This is the documented exception to the universal-tags standard — see SCOPE.md.
###############################################################################

variable "name" {
 description = <<EOT
Friendly name of the IAM group. REQUIRED. FORCE-NEW — changing this destroys and
recreates the group (and breaks anything that references it by name). Group names
are unique within the account.
EOT
 type = string

 validation {
 condition = can(regex("^[a-zA-Z0-9+=,.@_-]{1,128}$", var.name))
 error_message = "name must be 1-128 chars of alphanumerics or +=,.@_- (IAM group name charset)."
 }
}

###############################################################################
# Optional group configuration
###############################################################################

variable "path" {
 description = <<EOT
IAM path for the group. FORCE-NEW. Must begin and end with "/" (or be "/" alone).
Paths are useful for organizing and scoping groups (e.g. "/teams/"). The path is
embedded in the group ARN (arn:aws:iam::<account>:group/<path><name>).
EOT
 type = string
 default = "/"

 validation {
 condition = can(regex("^/(.*/)?$", var.path))
 error_message = "path must begin and end with '/' (e.g. '/', '/teams/')."
 }
}

###############################################################################
# Attached permissions (child collections)
###############################################################################

variable "managed_policy_arns" {
 description = <<EOT
Set of managed-policy ARNs to attach to the group, each rendered as one
aws_iam_group_policy_attachment. Supply least-privilege customer-managed policies
(from tf_mod_aws_iam_policy) or AWS-managed policy ARNs
(arn:aws:iam::aws:policy/...). Default 10 managed policies attachable per group.
EOT
 type = set(string)
 default = []

 validation {
 condition = alltrue([for arn in var.managed_policy_arns: can(regex("^arn:aws[a-zA-Z-]*:iam::", arn))])
 error_message = "Every managed_policy_arns entry must be an IAM policy ARN (arn:aws:iam::...)."
 }
}

variable "inline_policies" {
 description = <<EOT
Map of inline policies to embed in the group, keyed by inline-policy name. Each
value's policy is a JSON-encoded IAM policy document (build it with jsonencode()
or aws_iam_policy_document). Rendered as aws_iam_group_policy resources via
for_each. This module takes exclusive ownership of these named inline policies —
do not also manage them out of band. Inline policies are not taggable.

 inline_policies = {
 s3-read = {
 policy = jsonencode({ Version = "2012-10-17", Statement = [...] })
 }
 }
EOT
 type = map(object({
 policy = string
 }))
 default = {}

 validation {
 condition = alltrue([for k, v in var.inline_policies: can(jsondecode(v.policy))])
 error_message = "Each inline_policies value's policy must be a valid JSON-encoded IAM policy document."
 }
}

###############################################################################
# Membership (authoritative roster)
###############################################################################

variable "members" {
 description = <<EOT
The group's user roster — a set of IAM user names that already exist (wire names
from tf_mod_aws_iam_user). Rendered as a single AUTHORITATIVE
aws_iam_group_membership: it manages the COMPLETE membership set, so users added
out of band are removed on the next apply, and an empty set ([]) authoritatively
empties the group.

Leave null (default) to NOT manage membership at all (opt out — manage members
elsewhere, e.g. via aws_iam_user_group_membership from tf_mod_aws_iam_user). Do
not manage the same users from both places, or the two fight (perpetual diffs).
EOT
 type = set(string)
 default = null
}
