###############################################################################
# IAM group (keystone)
#
# IAM groups are NOT taggable — there is no tags argument on aws_iam_group and
# no tags_all attribute. Permissions and membership are managed by the dedicated
# child resources below, NOT via deprecated group arguments.
###############################################################################

resource "aws_iam_group" "this" {
 name = var.name
 path = var.path
}

###############################################################################
# Inline policies — exclusive set owned by this module
###############################################################################

resource "aws_iam_group_policy" "this" {
 for_each = var.inline_policies

 name = each.key
 group = aws_iam_group.this.name
 policy = each.value.policy
}

###############################################################################
# Managed-policy attachments
###############################################################################

resource "aws_iam_group_policy_attachment" "this" {
 for_each = var.managed_policy_arns

 group = aws_iam_group.this.name
 policy_arn = each.value
}

###############################################################################
# Authoritative membership roster
#
# Guarded via for_each (no count): the "this" key materializes only when the
# caller supplies a members set. When supplied, aws_iam_group_membership manages
# the COMPLETE roster (an empty set authoritatively empties the group); when
# members is null the module manages no membership at all (opt-out).
###############################################################################

resource "aws_iam_group_membership" "this" {
 for_each = var.members != null ? { this = var.members }: {}

 name = "${var.name}-membership"
 group = aws_iam_group.this.name
 users = tolist(each.value)
}
