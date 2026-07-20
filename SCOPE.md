# terraform-aws-iam-group — SCOPE

Composite module for a single IAM group and its attached permissions and
membership. Groups are the recommended way to grant a common permission set to a
set of IAM users; this module owns the group, its inline and managed-policy
attachments, and its membership roster.

- **Module type:** Composite
- **Primary resource (keystone):** `aws_iam_group.this`

## In-scope resources

The module manages **all** of the following (allow-list):

- `aws_iam_group` — keystone (name, path)
- `aws_iam_group_policy` — inline policies (`for_each` over `map(object)`)
- `aws_iam_group_policy_attachment` — managed-policy attachments (`for_each` over a set of ARNs)
- `aws_iam_group_membership` — the group's user roster

## Out-of-scope resources (consumed by reference)

Referenced by `arn`/`id`/name, never created here:

- Managed policies attached by ARN — from `terraform-aws-iam-policy` / AWS-managed
- IAM users placed in the group — by name, from `terraform-aws-iam-user`

## Consumes

| Input | Type | Source module |
|---|---|---|
| `managed_policy_arns` | `set(string)` (policy ARNs) | `terraform-aws-iam-policy` / AWS-managed |
| `members` | `set(string)` (user names) | `terraform-aws-iam-user` |

## Required IAM permissions

| Action | Required for |
|---|---|
| `iam:CreateGroup`, `iam:DeleteGroup`, `iam:GetGroup` | Group lifecycle |
| `iam:PutGroupPolicy`, `iam:DeleteGroupPolicy`, `iam:GetGroupPolicy` | Inline policies |
| `iam:AttachGroupPolicy`, `iam:DetachGroupPolicy`, `iam:ListAttachedGroupPolicies` | Managed-policy attachments |
| `iam:AddUserToGroup`, `iam:RemoveUserFromGroup`, `iam:GetGroup` | Membership management |

- IAM groups are **not taggable** — there is no `iam:TagGroup`, and the module
  exposes no `tags` argument on the group (see Provider gotchas).
- No `iam:PassRole` needed. `iam:CreateServiceLinkedRole` not applicable.

## AWS Prerequisites

- **No service-linked role** required to create an IAM group.
- **Global service:** IAM is region-less; no `region` variable. Group ARN has no region segment.
- **Members must exist:** users named in `members` must already exist (wire names from
  `terraform-aws-iam-user`).
- **Quotas:** default 300 groups per account; a user may belong to 10 groups; 10
  managed policies attachable per group.
- **Name uniqueness:** group `name` is unique within the account.

## Emits

| Output | Description | Consumed by |
|---|---|---|
| `id` | Group name (the IAM group id) | references / CLI |
| `arn` | Group ARN (`arn:aws:iam::<account>:group/<path><name>`) — cross-resource reference type | policy `Resource` references |
| `name` | Group name | membership references |
| `unique_id` | Stable internal group id (`AGPA...`) | audit / policy conditions |
| `members` | The group's user roster | governance/audit |

> **No `tags_all` output** — `aws_iam_group` does not support tags. This is the
> documented exception to the universal-tags rule for this module.

## Provider gotchas

- **No tags.** `aws_iam_group` has no `tags` argument; the module therefore exposes
  no `tags` variable and emits no `tags_all`. This is a deliberate, documented
  exception to the universal-tags standard.
- **`name` and `path` are FORCE-NEW.** Renaming destroys and recreates the group.
- **`arn` is the cross-resource reference type** (no region segment — IAM is global).
- **`aws_iam_group_membership` is authoritative.** It manages the *complete* membership
  set — users added out-of-band are removed on the next apply. Do not also manage the
  same users via `aws_iam_user_group_membership` from `terraform-aws-iam-user`, or the two
  fight (perpetual diffs).
- **Eventual consistency.** A new group may not be immediately reflected in `GetGroup`.

## Secure-by-default decisions

| Posture | Default | Opt-out |
|---|---|---|
| Membership model | authoritative roster (`aws_iam_group_membership`) | manage members elsewhere (not recommended) |
| Permissions | least-privilege managed/inline policies supplied by caller | n/a |

> IAM groups hold no data at rest and are not taggable, so encryption/tagging
> defaults are N/A; the secure posture is least-privilege policy attachment +
> an authoritative, drift-detecting membership roster.

## Design decisions

- One composite owns the group plus the resources that are meaningless without it
  (inline policies, managed-policy attachments, membership), so a caller gets a
  fully-provisioned permission group from a single call.
- Membership uses the **authoritative** `aws_iam_group_membership` so drift is
  detected and corrected — the standard chosen so the group roster is the source of truth.
- Managed policies attached by ARN are authored by `terraform-aws-iam-policy`.
- No `tags`/`tags_all` (provider limitation) and no `region` variable (IAM is global).
