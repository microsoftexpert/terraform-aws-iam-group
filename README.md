# 🟧 AWS **IAM Group** Terraform Module

> **A complete IAM permission group in one call** — the group plus its inline policies, managed-policy attachments, and an authoritative, drift-detecting membership roster. Built for the AWS provider **v6.x**.

![Terraform](https://img.shields.io/badge/Terraform-%3E%3D1.12-7B42BC)
![aws](https://img.shields.io/badge/aws-6.x-FF9900)
![module](https://img.shields.io/badge/module-v1.0.0-1F6FEB)
![type](https://img.shields.io/badge/type-composite-8957E5)
![resources](https://img.shields.io/badge/resources-4-2E7D32)

---

## 🧩 Overview

- 👥 Creates one **`aws_iam_group`** (the keystone) with a configurable `name` and `path`.
- 📎 Attaches any number of **managed policies** by ARN (`aws_iam_group_policy_attachment`, one per ARN).
- 📝 Embeds any number of **inline policies** (`aws_iam_group_policy`, `for_each` over a name-keyed map).
- 🧑‍🤝‍🧑 Manages an **authoritative membership roster** (`aws_iam_group_membership`) — the group is the source of truth for who belongs.
- 🌐 IAM is a **global** service: no `region` variable, and the group ARN carries no region segment.
- 🔒 No data at rest, no public surface — the secure posture here is **least-privilege policy + drift-corrected membership**.

> 💡 **Why it matters:** Groups are the recommended way to grant a common permission set to many users. One module call yields a fully-provisioned, audited permission group instead of a scattering of hand-managed attachments.

> ⚠️ **No tags.** `aws_iam_group` has no `tags` argument (IAM groups are not taggable), so this module deliberately exposes **no `tags` variable** and emits **no `tags_all` output**. This is the documented exception to the universal-tags standard — see [Design Principles](#-design-principles).

---

## ❤️ Support this project

If these Terraform modules have been helpful to you or your organization, I'd appreciate your support in any of the following ways:

- ⭐ **Star this repository** to help others discover this Terraform module.
- 🤝 **Connect with me on LinkedIn:** [linkedin.com/in/microsoftexpert](https://www.linkedin.com/in/microsoftexpert)
- ☕ **Buy me a coffee:** [buymeacoffee.com/microsoftexpert](https://buymeacoffee.com/microsoftexpert)

Whether it's a star, a professional connection, or a coffee, every gesture helps keep these modules actively maintained and continually improving. Thank you for being part of the community!

---

## 🗺️ Where this fits in the family

```mermaid
flowchart LR
 policy["terraform-aws-iam-policy<br/>(managed policies)"]
 user["terraform-aws-iam-user<br/>(IAM users)"]
 group["terraform-aws-iam-group<br/>(this module)"]
 role["terraform-aws-iam-role"]

 policy -->|"managed_policy_arns"| group
 user -->|"member user names"| group
 group -.->|"grants common<br/>permission set to users"| user
 role -.->|"sibling identity module"| group

 style group fill:#FF9900,color:#fff
```

- **Consumes** managed-policy ARNs from `terraform-aws-iam-policy` (or AWS-managed policy ARNs).
- **Consumes** IAM user names from `terraform-aws-iam-user` for its membership roster.
- **Sibling** to `terraform-aws-iam-role` — roles are assumed by services/federated principals; groups grant a shared permission set to human users.

---

## 🧬 What this module builds

```mermaid
flowchart TD
 this["aws_iam_group.this<br/>(keystone: name, path)"]
 inline["aws_iam_group_policy.this<br/>(inline policies — for_each)"]
 attach["aws_iam_group_policy_attachment.this<br/>(managed-policy ARNs — for_each)"]
 member["aws_iam_group_membership.this<br/>(authoritative roster — guarded)"]

 this --> inline
 this --> attach
 this --> member

 style this fill:#FF9900,color:#fff
```

| Resource | Role | Cardinality |
|---|---|---|
| `aws_iam_group.this` | Keystone group (`name`, `path`) | 1 |
| `aws_iam_group_policy.this` | Inline policies, exclusive set owned by this module | `for_each` over `inline_policies` |
| `aws_iam_group_policy_attachment.this` | Managed-policy attachments | `for_each` over `managed_policy_arns` |
| `aws_iam_group_membership.this` | Authoritative user roster | 0 or 1 (guarded by `members != null`) |

---

## ✅ Provider / Versions

| Requirement | Version |
|---|---|
| Terraform | `>= 1.12.0` |
| `hashicorp/aws` | `>= 6.0, < 7.0` |

No `provider {}` block is declared inside the module — it inherits the caller's configured AWS provider (credentials + region resolved at the root). IAM is global, so the region only affects the STS endpoint, not where the group lives.

---

## 🔑 Required IAM Permissions

The principal running Terraform (local profile / SSO / OIDC-federated role) needs the least-privilege actions below.

| Action | Required for | Notes |
|---|---|---|
| `iam:CreateGroup` | Group creation | — |
| `iam:GetGroup` | Read group + membership | Also used to list current members |
| `iam:DeleteGroup` | Group destroy | Group must be empty of policies/members first (graph handles ordering) |
| `iam:PutGroupPolicy` | Create/update inline policies | One per `inline_policies` entry |
| `iam:GetGroupPolicy` | Read inline policy state | — |
| `iam:DeleteGroupPolicy` | Remove inline policies | On key removal or destroy |
| `iam:ListGroupPolicies` | Refresh inline-policy set | — |
| `iam:AttachGroupPolicy` | Attach managed policies | One per `managed_policy_arns` entry |
| `iam:DetachGroupPolicy` | Detach managed policies | On removal or destroy |
| `iam:ListAttachedGroupPolicies` | Refresh attachment set | — |
| `iam:AddUserToGroup` | Add roster members | Only when `members` is managed |
| `iam:RemoveUserFromGroup` | Remove roster members | Authoritative — removes out-of-band adds |

> ℹ️ **No `iam:TagGroup`** — IAM groups are not taggable, so no tagging permission is required.
> ℹ️ **No `iam:PassRole`** — groups grant permissions to users, they are not passed to a service.
> ℹ️ **No service-linked role** is auto-created by this module.

---

## 📋 AWS Prerequisites

- **No service-linked role** is required to create an IAM group.
- **Global service.** IAM is region-less; this module declares no `region` variable. The group ARN has the form `arn:aws:iam::<account>:group/<path><name>` (no region segment). Provider credentials/region are still required for the STS/IAM endpoint.
- **Members must already exist.** Every user name in `members` must be a pre-existing IAM user — wire names from `terraform-aws-iam-user`. Referencing a non-existent user fails the apply.
- **Service quotas** ([IAM and STS quotas](https://docs.aws.amazon.com/IAM/latest/UserGuide/reference_iam-quotas.html)):
 - **300** groups per account (default; raisable).
 - **10** groups a single user can belong to (default; raisable).
 - **10** managed policies attachable per group (default; raisable).
 - Inline-policy aggregate size limit applies per group; group `name` ≤ 128 chars.
- **Name uniqueness.** The group `name` must be unique within the account.

---

## 📁 Module Structure

```text
terraform-aws-iam-group/
├── providers.tf # terraform{} + required_providers (aws >= 6.0, < 7.0); no provider{} block
├── variables.tf # name, path, managed_policy_arns, inline_policies, members
├── main.tf # aws_iam_group.this + inline/attachment/membership children
├── outputs.tf # id, arn, name, unique_id, path, inline_policy_names, attached_managed_policy_arns, members
├── README.md # this file
└── SCOPE.md # boundary, IAM permissions, prerequisites, gotchas
```

---

## ⚙️ Quick Start

Smallest working call — a group with one AWS-managed policy and two members:

```hcl
module "developers_group" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-iam-group?ref=v1.0.0"

  name = "developers"

  managed_policy_arns = [
    "arn:aws:iam::aws:policy/ReadOnlyAccess",
  ]

  members = [
    module.user_alice.name,
    module.user_bob.name,
  ]
}
```

---

## 🔌 Cross-Module Contract

**Consumes**

| Input | Type | Source module |
|---|---|---|
| `managed_policy_arns` | `set(string)` (policy ARNs) | `terraform-aws-iam-policy` / AWS-managed |
| `members` | `set(string)` (user names) | `terraform-aws-iam-user` |

**Emits**

| Output | Description | Consumed by |
|---|---|---|
| `id` | Group name (the IAM group id) | references / CLI |
| `arn` | Group ARN (`arn:aws:iam::<account>:group/<path><name>`) | policy `Resource` references, audit |
| `name` | Group name | membership references, `terraform-aws-iam-user` |
| `unique_id` | Stable internal id (`AGPA…`) | audit / policy conditions |
| `path` | IAM path of the group | governance |
| `inline_policy_names` | Names of inline policies managed here | audit |
| `attached_managed_policy_arns` | Set of attached managed-policy ARNs | audit / drift checks |
| `members` | The group's user roster | governance / audit |

> ℹ️ No `tags_all` output — see the no-tags note in [Overview](#-overview).

---

## 📚 Example Library

<details>
<summary><strong>1 · Minimal — group only</strong></summary>

```hcl
module "auditors" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-iam-group?ref=v1.0.0"
  name   = "auditors"
}
```
</details>

<details>
<summary><strong>2 · Group under an organizational path</strong></summary>

```hcl
module "platform_team" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-iam-group?ref=v1.0.0"
  name   = "platform"
  path   = "/teams/" # FORCE-NEW — embedded in the ARN
}
```
</details>

<details>
<summary><strong>3 · Attach AWS-managed policies</strong></summary>

```hcl
module "billing_group" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-iam-group?ref=v1.0.0"
  name   = "billing"

  managed_policy_arns = [
    "arn:aws:iam::aws:policy/job-function/Billing",
    "arn:aws:iam::aws:policy/AWSBillingReadOnlyAccess",
  ]
}
```
</details>

<details>
<summary><strong>4 · Attach a customer-managed policy from <code>terraform-aws-iam-policy</code></strong></summary>

```hcl
module "s3_reporting_policy" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-iam-policy?ref=v1.0.0"
  name   = "s3-reporting-read"
  policy = data.aws_iam_policy_document.s3_reporting.json
}

module "reporting_group" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-iam-group?ref=v1.0.0"
  name   = "reporting"

  managed_policy_arns = [module.s3_reporting_policy.arn]
}
```
</details>

<details>
<summary><strong>5 · Inline policy (least-privilege, single statement)</strong></summary>

```hcl
module "logs_group" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-iam-group?ref=v1.0.0"
  name   = "log-readers"

  inline_policies = {
    cloudwatch-logs-read = {
      policy = jsonencode({
        Version = "2012-10-17"
        Statement = [{
          Sid      = "ReadLogs"
          Effect   = "Allow"
          Action   = ["logs:GetLogEvents", "logs:DescribeLogGroups", "logs:DescribeLogStreams"]
          Resource = "*"
        }]
      })
    }
  }
}
```
</details>

<details>
<summary><strong>6 · Multiple inline policies (name-keyed map)</strong></summary>

```hcl
module "ops_group" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-iam-group?ref=v1.0.0"
  name   = "ops"

  inline_policies = {
    ec2-describe = {
      policy = jsonencode({
        Version   = "2012-10-17"
        Statement = [{ Effect = "Allow", Action = "ec2:Describe*", Resource = "*" }]
      })
    }
    ssm-session = {
      policy = jsonencode({
        Version   = "2012-10-17"
        Statement = [{ Effect = "Allow", Action = "ssm:StartSession", Resource = "*" }]
      })
    }
  }
}
```
</details>

<details>
<summary><strong>7 · Authoritative membership roster</strong></summary>

```hcl
module "devs_group" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-iam-group?ref=v1.0.0"
  name   = "developers"

  # Authoritative: anyone added out-of-band is removed on the next apply.
  members = [
    module.user_alice.name,
    module.user_bob.name,
    module.user_carol.name,
  ]
}
```
</details>

<details>
<summary><strong>8 · Authoritatively empty the group</strong></summary>

```hcl
module "frozen_group" {
  source  = "git::https://github.com/microsoftexpert/terraform-aws-iam-group?ref=v1.0.0"
  name    = "frozen"
  members = [] # empty SET, not null → roster is managed and forced empty
}
```
</details>

<details>
<summary><strong>9 · Secure-by-default opt-out — do NOT manage membership here</strong></summary>

Leave `members = null` (the default) when membership is managed elsewhere (e.g. via
`aws_iam_user_group_membership` from `terraform-aws-iam-user`). Do **not** manage the same users
from both places, or the two resources fight (perpetual diffs).

```hcl
module "byo_membership_group" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-iam-group?ref=v1.0.0"
  name   = "byo-membership"
  # members omitted → null → no aws_iam_group_membership created
  managed_policy_arns = ["arn:aws:iam::aws:policy/ReadOnlyAccess"]
}
```
</details>

<details>
<summary><strong>10 · Everything together — policies + inline + roster</strong></summary>

```hcl
module "data_engineers" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-iam-group?ref=v1.0.0"
  name   = "data-engineers"
  path   = "/teams/data/"

  managed_policy_arns = [
    "arn:aws:iam::aws:policy/AmazonAthenaFullAccess",
    module.glue_policy.arn,
  ]

  inline_policies = {
    s3-lake-read = {
      policy = jsonencode({
        Version   = "2012-10-17"
        Statement = [{ Effect = "Allow", Action = "s3:GetObject", Resource = "${module.lake_bucket.arn}/*" }]
      })
    }
  }

  members = [module.user_dave.name, module.user_erin.name]
}
```
</details>

<details>
<summary><strong>11 · Consume the group ARN in a policy condition</strong></summary>

```hcl
module "admins" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-iam-group?ref=v1.0.0"
  name   = "admins"
}

output "admins_group_arn" {
  value = module.admins.arn # arn:aws:iam::<account>:group/admins
}
```
</details>

<details>
<summary><strong>12 · Cross-module composition finale — policy + users + group</strong></summary>

```hcl
# 1) A customer-managed policy
module "reporting_policy" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-iam-policy?ref=v1.0.0"
  name   = "reporting-read"
  policy = data.aws_iam_policy_document.reporting.json
}

# 2) The users
module "user_alice" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-iam-user?ref=v1.0.0"
  name   = "alice"
}

module "user_bob" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-iam-user?ref=v1.0.0"
  name   = "bob"
}

# 3) The group wires both together
module "reporting_group" {
  source = "git::https://github.com/microsoftexpert/terraform-aws-iam-group?ref=v1.0.0"
  name   = "reporting"

  managed_policy_arns = [module.reporting_policy.arn]
  members             = [module.user_alice.name, module.user_bob.name]

  inline_policies = {
    self-service-mfa = {
      policy = jsonencode({
        Version   = "2012-10-17"
        Statement = [{ Effect = "Allow", Action = ["iam:ChangePassword", "iam:CreateVirtualMFADevice"], Resource = "*" }]
      })
    }
  }
}
```
</details>

---

## 📥 Inputs

- **Core:** `name` (required, FORCE-NEW), `path` (default `"/"`, FORCE-NEW).
- **Permissions:** `managed_policy_arns` (`set(string)`, default `[]`), `inline_policies` (`map(object({ policy = string }))`, default `{}`).
- **Membership:** `members` (`set(string)`, default `null` — `null` = unmanaged, `[]` = authoritatively empty).


---

## 🧾 Outputs

- `id` — the group name (IAM group id).
- `arn` — the group ARN (cross-resource reference type).
- `name` — the group name.
- `unique_id` — the stable internal id (`AGPA…`).
- `path` — the IAM path.
- `inline_policy_names` — keys of the inline policies managed here.
- `attached_managed_policy_arns` — set of attached managed-policy ARNs.
- `members` — the roster (empty when `members = null` or the group is authoritatively empty).

No `sensitive` outputs — IAM groups carry no secrets. No `tags_all` output (groups are untaggable).

---

## 🧠 Architecture Notes

- **ARN format:** `arn:aws:iam::<account-id>:group/<path><name>` — there is **no region segment** because IAM is a global service. The `path` is embedded between `group/` and `name`.
- **`id` format:** the group `id` equals the group `name`.
- **`unique_id` format:** an AWS-assigned stable string prefixed `AGPA…` that survives renames-by-recreate at the API level (a new id is minted on recreate).
- **Force-new fields:** both `name` and `path` are **FORCE-NEW** — changing either destroys and recreates the group, breaking any reference to it by name/ARN.
- **Tags ↔ tags_all ↔ default_tags:** **N/A.** `aws_iam_group` has no `tags` argument and no `tags_all` attribute. Provider `default_tags` does not apply to IAM groups. This is why the module exposes no `tags` variable and no `tags_all` output.
- **Eventual consistency:** a newly created group may not be immediately reflected by `GetGroup`; dependent operations can transiently fail and succeed on retry.
- **Authoritative membership:** `aws_iam_group_membership` manages the **complete** roster. Users added out-of-band are removed on the next apply. The membership resource is guarded by `for_each` (not `count`) so that `members = null` materializes no resource at all (clean opt-out) while `members = []` materializes the resource with an empty roster (authoritatively empty).
- **Destroy ordering:** the resource graph removes inline policies, managed-policy attachments, and the membership before the group itself — a group cannot be deleted while it still has attached policies or members. No ENI/NAT-style ordering hazards apply to IAM.
- **us-east-1:** not applicable — IAM is global, not a us-east-1-only global service like CloudFront/WAFv2/ACM-for-CloudFront.

---

## 🧱 Design Principles

- **Least-privilege by construction.** Permissions come only from caller-supplied managed/inline policies — the module adds no implicit grants.
- **Authoritative membership is the secure default.** `aws_iam_group_membership` detects and corrects drift so the declared roster is the source of truth.
 - **Opt-out:** set `members = null` to not manage membership at all (manage it elsewhere). Documented because it surrenders drift detection.
- **Inline policies are an exclusive set.** The module owns the named inline policies it declares; do not manage the same names out of band.
- **No tags / no `tags_all` (provider limitation).** `aws_iam_group` is not taggable — this is the explicit, documented exception to the universal-tags standard. Governance metadata must live on the policies, users, or roles around the group, not on the group itself.
- **No `region` variable.** IAM is global; region is the caller's provider concern and does not affect where the group lives.
- **No credentials in the module.** The AWS provider resolves credentials via the standard chain (env / SSO / `assume_role` / OIDC) at the root — never as module variables or outputs.

---

## 🚀 Runbook

```bash
terraform init -backend=false
terraform validate
terraform fmt -check
terraform plan # requires valid AWS credentials (profile / SSO / OIDC) + region
terraform apply
terraform output
```

> ⚠️ Pin the module with `?ref=v1.0.0` — never track a branch.
> ℹ️ `plan`/`apply` require valid AWS credentials and a configured region (for the IAM/STS endpoint), even though IAM resources are global.

---

## 🧪 Testing

- `terraform init -backend=false` then `terraform validate` — offline, no credentials needed.
- `terraform fmt -check` — style gate.
- `plan` against a sandbox account to confirm the group, attachments, inline policies, and roster materialize as expected.
- Verify authoritative membership: add a user to the group out-of-band, re-run `plan`, and confirm Terraform proposes to remove it.

---

## 💬 Example Output

```text
Apply complete! Resources: 4 added, 0 changed, 0 destroyed.

Outputs:

arn = "arn:aws:iam::123456789012:group/teams/data/data-engineers"
attached_managed_policy_arns = toset([
 "arn:aws:iam::aws:policy/AmazonAthenaFullAccess",
])
id = "data-engineers"
inline_policy_names = ["s3-lake-read"]
members = ["dave", "erin"]
name = "data-engineers"
path = "/teams/data/"
unique_id = "AGPAEXAMPLEID1234567"
```

---

## 🔍 Troubleshooting

- **`EntityAlreadyExists` on create** — the group `name` is already used in the account (names are account-unique). Choose another name or import the existing group.
- **`NoSuchEntity` referencing a member** — a user name in `members` does not exist. Create it first (wire from `terraform-aws-iam-user`).
- **Perpetual membership diffs** — the same users are managed both here (`members`) and via `aws_iam_user_group_membership` elsewhere. Pick one owner: keep `members` here, or set `members = null` and manage membership at the user side.
- **Members keep disappearing** — that's the authoritative roster correcting out-of-band additions. Add them to `members` or opt out with `members = null`.
- **Rename appears to destroy/recreate** — `name` and `path` are FORCE-NEW. Expect a destroy+create and update downstream references to the new ARN.
- **Credential-chain failures** (`NoCredentialProviders`, `ExpiredToken`) — the provider couldn't resolve credentials. Confirm `AWS_PROFILE` / SSO session / OIDC role assumption at the root; the module holds no credentials.
- **IAM permission denials** — the running principal is missing one of the actions in [Required IAM Permissions](#-required-iam-permissions) (commonly `iam:AttachGroupPolicy` or `iam:AddUserToGroup`).
- **Quota errors** (`LimitExceeded`) — you hit the per-group managed-policy limit (10) or the per-user group limit (10). Request a quota increase or consolidate policies.
- **Tag drift?** — not applicable: IAM groups are untaggable, so provider `default_tags` never touch them and there is nothing to drift.

---

## 🔗 Related Docs

- Terraform Registry — `aws_iam_group`, `aws_iam_group_policy`, `aws_iam_group_policy_attachment`, `aws_iam_group_membership`
- AWS — *IAM user groups* (managing groups, attaching policies)
- AWS — *Managed policies and inline policies*
- AWS — *IAM and AWS STS quotas*
- Sibling modules — `terraform-aws-iam-policy`, `terraform-aws-iam-user`, `terraform-aws-iam-role`

---

> 🧡 *"Infrastructure as Code should be standardized, consistent, and secure."*
