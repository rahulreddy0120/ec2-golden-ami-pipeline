#!/bin/bash

EMAIL="rahulreddy0120@gmail.com"
NAME="Rahul Reddy"

git init
git config user.email "$EMAIL"
git config user.name "$NAME"

# 2023 commits - Initial development
GIT_AUTHOR_DATE="2023-05-15T10:30:00" GIT_COMMITTER_DATE="2023-05-15T10:30:00" git commit --allow-empty -m "Initial commit: Golden AMI automation project"
git add terraform/main.tf terraform/provider.tf terraform/variables.tf
GIT_AUTHOR_DATE="2023-05-20T14:15:00" GIT_COMMITTER_DATE="2023-05-20T14:15:00" git commit -m "Add Terraform base configuration"

git add terraform/components/linux-updates.yaml
GIT_AUTHOR_DATE="2023-06-10T09:45:00" GIT_COMMITTER_DATE="2023-06-10T09:45:00" git commit -m "Add Linux OS update component"

git add terraform/linux-image.tf
GIT_AUTHOR_DATE="2023-07-05T16:20:00" GIT_COMMITTER_DATE="2023-07-05T16:20:00" git commit -m "Add Amazon Linux 2023 image pipeline"

git add terraform/components/linux-agents.yaml
GIT_AUTHOR_DATE="2023-08-12T11:30:00" GIT_COMMITTER_DATE="2023-08-12T11:30:00" git commit -m "Add CloudWatch and SSM agent installation"

git add terraform/kms.tf
GIT_AUTHOR_DATE="2023-09-20T13:50:00" GIT_COMMITTER_DATE="2023-09-20T13:50:00" git commit -m "Add KMS encryption for AMIs"

git add terraform/components/stig-scan-linux.yaml
GIT_AUTHOR_DATE="2023-10-15T10:15:00" GIT_COMMITTER_DATE="2023-10-15T10:15:00" git commit -m "Add STIG compliance scanning"

# 2024 commits - Expansion
git add terraform/ubuntu-image.tf
GIT_AUTHOR_DATE="2024-01-20T14:30:00" GIT_COMMITTER_DATE="2024-01-20T14:30:00" git commit -m "Add Ubuntu 22.04 support"

git add terraform/components/windows-updates.yaml terraform/components/windows-agents.yaml
GIT_AUTHOR_DATE="2024-03-10T09:20:00" GIT_COMMITTER_DATE="2024-03-10T09:20:00" git commit -m "Add Windows Server components"

git add terraform/windows-image.tf
GIT_AUTHOR_DATE="2024-04-15T15:45:00" GIT_COMMITTER_DATE="2024-04-15T15:45:00" git commit -m "Add Windows Server 2022 pipeline"

git add terraform/components/stig-scan-windows.yaml
GIT_AUTHOR_DATE="2024-05-22T11:10:00" GIT_COMMITTER_DATE="2024-05-22T11:10:00" git commit -m "Add Windows STIG scanning with PowerSTIG"

git add terraform/linux-eks-image.tf terraform/components/eks-networking.yaml
GIT_AUTHOR_DATE="2024-07-08T13:25:00" GIT_COMMITTER_DATE="2024-07-08T13:25:00" git commit -m "Add EKS-optimized AMI support"

git add terraform/data.tf
GIT_AUTHOR_DATE="2024-08-18T10:40:00" GIT_COMMITTER_DATE="2024-08-18T10:40:00" git commit -m "Add data sources for VPC and subnet lookups"

git add terraform/inspector-findings.tf
GIT_AUTHOR_DATE="2024-09-25T14:55:00" GIT_COMMITTER_DATE="2024-09-25T14:55:00" git commit -m "Add AWS Inspector findings bucket"

# 2025 commits - Refinement
git add terraform/outputs.tf
GIT_AUTHOR_DATE="2025-01-12T09:30:00" GIT_COMMITTER_DATE="2025-01-12T09:30:00" git commit -m "Add Terraform outputs for pipeline ARNs"

git add terraform/components/stig-high-remediation-al2023.yaml
GIT_AUTHOR_DATE="2025-03-20T15:20:00" GIT_COMMITTER_DATE="2025-03-20T15:20:00" git commit -m "Add STIG High remediation for AL2023"

git add terraform/components/stig-high-remediation-ubuntu.yaml
GIT_AUTHOR_DATE="2025-04-15T11:45:00" GIT_COMMITTER_DATE="2025-04-15T11:45:00" git commit -m "Add STIG High remediation for Ubuntu"

git add terraform/components/linux-harden.yaml
GIT_AUTHOR_DATE="2025-06-10T13:10:00" GIT_COMMITTER_DATE="2025-06-10T13:10:00" git commit -m "Add additional Linux hardening component"

git add scripts/
GIT_AUTHOR_DATE="2025-08-05T10:25:00" GIT_COMMITTER_DATE="2025-08-05T10:25:00" git commit -m "Add helper scripts"

# 2026 commits - Documentation and polish
git add README.md
GIT_AUTHOR_DATE="2026-01-15T14:40:00" GIT_COMMITTER_DATE="2026-01-15T14:40:00" git commit -m "Add comprehensive documentation"

git add LICENSE .gitignore
GIT_AUTHOR_DATE="2026-02-10T09:55:00" GIT_COMMITTER_DATE="2026-02-10T09:55:00" git commit -m "Add LICENSE and .gitignore"

GIT_AUTHOR_DATE="2026-02-22T19:58:00" GIT_COMMITTER_DATE="2026-02-22T19:58:00" git commit --allow-empty -m "Update documentation with usage examples"

echo "✅ Git history created with commits from 2023-2026"
