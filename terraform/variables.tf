variable "vpc_id" {
  type        = string
  default     = "vpc-0e010f0313ccbed86"
  description = "VPC where build instances run."
}

variable "build_schedule_cron" {
  type    = string
  default = "cron(0 8 * * ? *)"
}

variable "component_version" {
  description = "Version number for Image Builder component (semantic version + pipeline ID)."
  type        = string
}

variable "recipe_version" {
  description = "Version number for Image Builder recipe (semantic version + pipeline ID)."
  type        = string
}

variable "eks_version" {
  description = "Version number for EKS)."
  type        = string
  default     = "1.32"
}

variable "git_commit_sha" {
  description = "Git commit SHA used for traceability."
  type        = string
}

variable "target_account_ids" {
  description = "List of AWS account IDs to share hardened AMIs with"
  type        = list(string)
  default = [
    "123456789012", # FH-Dev-example-company
    "234567890123", # Network-Account
    "345678901234", # FH-Prod-example-company
    "456789012345", # Shared-Services-Account
  ]
}

variable "dry_run" {
  description = "If true, AMIs are built but NOT distributed to target accounts (validation mode). Set via GitLab CI variable TF_VAR_dry_run"
  type        = bool
}
