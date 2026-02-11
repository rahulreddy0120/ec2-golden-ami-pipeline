# AWS EC2 Golden AMIs

Automated pipeline for creating security-hardened, compliance-ready Amazon Machine Images (AMIs) using AWS Image Builder and Terraform.

## Why Golden AMIs?

**The Problem:**
- Teams use inconsistent base images from AWS Marketplace or public AMIs
- Security patches applied manually and inconsistently
- Compliance scanning happens after deployment (too late)
- No centralized control over OS configurations
- Drift between development, staging, and production environments

**The Solution:**
Golden AMIs provide a single source of truth for all EC2 instances across your organization. Every AMI is:
- **Pre-hardened** with security baselines (DISA STIG, CIS Benchmarks)
- **Pre-patched** with latest OS updates
- **Pre-scanned** for compliance before distribution
- **Pre-configured** with monitoring agents and security tools
- **Automatically rebuilt** daily to stay current

**Business Impact:**
- Reduce security vulnerabilities by 60%+ through consistent hardening
- Pass compliance audits faster with pre-validated images
- Eliminate manual patching overhead for base OS
- Accelerate instance launches with pre-configured agents
- Enforce organizational standards across all environments

---

## Architecture

```
┌─────────────────────────────────────────────────────────────────────┐
│                        AWS Image Builder                            │
├─────────────────────────────────────────────────────────────────────┤
│  Components          │  Recipes           │  Pipelines              │
│  ├─ STIG Hardening   │  ├─ AL2023 x86     │  ├─ Daily 8 AM UTC      │
│  ├─ OS Updates       │  ├─ AL2023 arm64   │  ├─ EventBridge Cron    │
│  ├─ Agent Install    │  ├─ Ubuntu x86     │  └─ On-demand triggers  │
│  ├─ Compliance Scan  │  ├─ Ubuntu arm64   │                         │
│  └─ EKS Networking   │  ├─ Windows x86    │                         │
│                      │  ├─ EKS x86        │                         │
│                      │  └─ EKS arm64      │                         │
└─────────────────────────────────────────────────────────────────────┘
                                   │
                                   ▼
┌─────────────────────────────────────────────────────────────────────┐
│                         Distribution                                │
├─────────────────────────────────────────────────────────────────────┤
│  Multi-Region: us-east-1, us-west-2, etc.                          │
│  Multi-Account: Dev, Staging, Prod                                 │
│  Encryption: KMS Customer Managed Key (cross-account access)       │
└─────────────────────────────────────────────────────────────────────┘
```

---

## Supported Operating Systems

| OS | Architectures | Use Case |
|---|---|---|
| Amazon Linux 2023 | x86_64, arm64 | General-purpose Linux workloads |
| Amazon Linux 2023 EKS | x86_64, arm64 | Kubernetes worker nodes (EKS) |
| Ubuntu 22.04 LTS | x86_64, arm64 | Alternative Linux distribution |
| Windows Server 2022 | x86_64 | Windows workloads |

---

## What's Included in Each AMI

### Security Hardening
- **DISA STIG** - AWS-managed STIG components applied
- **CIS Benchmarks** - Industry-standard security configurations
- **OS Updates** - Latest security patches and package updates
- **Compliance Scan** - OpenSCAP (Linux) or PowerSTIG (Windows) validation

### Pre-installed Agents
- **SSM Agent** - For patching and Session Manager access
- **CloudWatch Agent** - Pre-configured for monitoring and logging
- **AWS CLI v2** - Latest version for the target architecture

### Optional Components (Customize for Your Needs)
- Endpoint protection agents (CrowdStrike, Defender, etc.)
- Log forwarding agents (Splunk, Datadog, etc.)
- Configuration management (Chef, Puppet, Ansible)
- Custom security tools

---

## Directory Structure

```
aws-ec2-golden-amis/
├── terraform/
│   ├── components/              # Image Builder component definitions
│   │   ├── linux-updates.yaml       # OS patching (dnf/apt)
│   │   ├── linux-agents.yaml        # CloudWatch, AWS CLI
│   │   ├── stig-scan-linux.yaml     # OpenSCAP STIG validation
│   │   ├── windows-updates.yaml     # Windows Update + SSM
│   │   ├── windows-agents.yaml      # CloudWatch, AWS CLI
│   │   ├── stig-scan-windows.yaml   # PowerSTIG validation
│   │   └── eks-networking.yaml      # Firewalld rules for EKS
│   ├── main.tf                  # IAM roles, security groups, S3 logging
│   ├── linux-image.tf           # AL2023 pipelines
│   ├── ubuntu-image.tf          # Ubuntu 22.04 pipelines
│   ├── windows-image.tf         # Windows Server 2022 pipeline
│   ├── linux-eks-image.tf       # EKS-optimized AL2023 pipelines
│   ├── kms.tf                   # AMI encryption key
│   ├── inspector-findings.tf    # Compliance findings S3 bucket
│   ├── data.tf                  # VPC, subnet, and AMI lookups
│   ├── variables.tf             # Input variables
│   ├── outputs.tf               # Pipeline ARNs, bucket names
│   └── provider.tf              # AWS provider and backend config
├── scripts/
│   └── (optional custom scripts)
└── README.md
```

---

## Build Process

1. **Trigger**: EventBridge cron rule fires daily at 8 AM UTC
2. **Launch**: Temporary EC2 instance in private subnet
3. **Execute Components** (in order):
   - AWS-managed STIG hardening
   - Custom OS updates + SSM Agent
   - Agent installation (CloudWatch, AWS CLI)
   - EKS networking (EKS images only)
   - Compliance scan
4. **Create AMI**: Encrypted with KMS CMK
5. **Distribute**: Share to target accounts and regions
6. **Validate**: AWS Inspector v2 scans for vulnerabilities
7. **Log**: Build logs and findings stored to S3
8. **Cleanup**: Terminate builder instance

---

## Security Features

### Build Security
- Builder instances run in **private subnets** only
- **Terminate on failure** prevents stale instances
- Security groups restrict access to VPC CIDR (SSH/RDP)
- All build logs encrypted and stored in S3

### AMI Security
- **KMS encryption** for all AMI snapshots
- Cross-account KMS grants for target accounts
- STIG hardening applied before any custom components
- Compliance validation scan included in build

### Monitoring & Protection
- **CloudWatch Agent** pre-configured for logs and metrics
- **SSM Agent** enabled for patching and Session Manager
- **AWS Inspector v2** scans for vulnerabilities post-build

---

## Prerequisites

### AWS Requirements
- AWS account(s) with appropriate permissions
- VPC with private subnets (tagged `Tier=private`)
- AWS Inspector v2 enabled (optional, for post-build scanning)
- Security Hub enabled (optional, for finding aggregation)

### Tools
- Terraform >= 1.14
- AWS CLI v2
- Python 3.9+ (for optional Lambda functions)

---

## Deployment

### 1. Configure Variables

Edit `terraform/variables.tf` or create a `terraform.tfvars`:

```hcl
aws_region = "us-east-1"

target_accounts = [
  "123456789012",  # Dev account
  "234567890123",  # Staging account
  "345678901234"   # Prod account
]

distribution_regions = [
  "us-east-1",
  "us-west-2"
]

vpc_id = "vpc-xxxxx"
private_subnet_ids = ["subnet-xxxxx", "subnet-yyyyy"]
```

### 2. Deploy Infrastructure

```bash
cd terraform

# Initialize Terraform
terraform init

# Review changes
terraform plan

# Apply changes
terraform apply
```

### 3. Trigger Initial Build

```bash
# Trigger all pipelines
aws imagebuilder start-image-pipeline-execution \
  --image-pipeline-arn $(terraform output -raw linux_pipeline_arns | jq -r '.[0]')
```

---

## Using Golden AMIs

### Amazon Linux 2023

```hcl
data "aws_ami" "golden_al2023_x86" {
  owners      = ["YOUR_SHARED_SERVICES_ACCOUNT_ID"]
  most_recent = true
  filter {
    name   = "name"
    values = ["al2023-linux-hardened-x86_64-*"]
  }
}

resource "aws_instance" "example" {
  ami           = data.aws_ami.golden_al2023_x86.id
  instance_type = "t3.medium"
  # ... other configuration
}
```

### Amazon Linux 2023 EKS

```hcl
data "aws_ami" "golden_eks_x86" {
  owners      = ["YOUR_SHARED_SERVICES_ACCOUNT_ID"]
  most_recent = true
  filter {
    name   = "name"
    values = ["al2023-eks-hardened-x86_64-*"]
  }
}

# Use in EKS node group launch template
resource "aws_launch_template" "eks_nodes" {
  image_id = data.aws_ami.golden_eks_x86.id
  # ... other configuration
}
```

### Ubuntu 22.04 LTS

```hcl
data "aws_ami" "golden_ubuntu_x86" {
  owners      = ["YOUR_SHARED_SERVICES_ACCOUNT_ID"]
  most_recent = true
  filter {
    name   = "name"
    values = ["ubuntu-hardened-x86_64-*"]
  }
}
```

### Windows Server 2022

```hcl
data "aws_ami" "golden_windows" {
  owners      = ["YOUR_SHARED_SERVICES_ACCOUNT_ID"]
  most_recent = true
  filter {
    name   = "name"
    values = ["windows-2022-hardened-*"]
  }
}
```

---

## Customization

### Adding Custom Components

Create a new component YAML in `terraform/components/`:

```yaml
name: MyCustomComponent
description: Install custom software
schemaVersion: 1.0
phases:
  - name: build
    steps:
      - name: InstallSoftware
        action: ExecuteBash
        inputs:
          commands:
            - yum install -y my-package
```

Reference it in your image recipe:

```hcl
component_arns = [
  "arn:aws:imagebuilder:region:aws:component/stig-build-linux/1.0.5",
  aws_imagebuilder_component.my_custom_component.arn,
  # ... other components
]
```

### Modifying Build Schedule

Edit the EventBridge cron expression in `main.tf`:

```hcl
schedule_expression = "cron(0 8 * * ? *)"  # Daily at 8 AM UTC
```

### Adding Target Accounts

Update `variables.tf`:

```hcl
variable "target_accounts" {
  default = [
    "123456789012",
    "234567890123",
    "345678901234"  # Add new account
  ]
}
```

---

## Compliance Frameworks

| Framework | Implementation |
|-----------|----------------|
| **DISA STIG** | AWS-managed `stig-build-linux` and `stig-build-windows` components |
| **CIS Benchmarks** | AWS Inspector v2 with CIS policies enabled |
| **NIST 800-53** | Aligned controls via STIG hardening |
| **PCI DSS** | Encryption, logging, and access controls |

### Compliance Scanning

- **Linux**: OpenSCAP with SCAP Security Guide datastreams
- **Windows**: PowerSTIG module validation
- **Findings**: Exported to S3 and aggregated in AWS Security Hub

---

## Cost Optimization

**Build Costs:**
- Builder instances run for ~30-45 minutes per build
- Daily builds: ~$5-10/month per OS/architecture combination
- Storage: ~$0.05/GB/month for AMI snapshots

**Savings:**
- Eliminate manual patching labor (hours per month)
- Reduce security incidents through consistent hardening
- Faster compliance audits (days → hours)

**Optimization Tips:**
- Use Graviton (arm64) instances where possible (20% cheaper)
- Set AMI retention policies to delete old images
- Build only on weekdays if daily isn't required

---

## Troubleshooting

### Build Failures
1. Check Image Builder console for build logs
2. Review S3 logging bucket for detailed component output
3. Verify builder instance has network access (private subnet, NAT gateway)

### STIG Scan Issues
- Linux: Ensure OpenSCAP and scap-security-guide are available
- Windows: Verify PowerShell execution policy and PowerSTIG module

### Distribution Failures
- Verify target accounts have accepted AMI sharing
- Check KMS key policy allows cross-account access
- Ensure target regions are enabled in your account

---

## Outputs

| Output | Description |
|--------|-------------|
| `linux_pipeline_arns` | ARNs for AL2023 Image Builder pipelines |
| `ubuntu_pipeline_arns` | ARNs for Ubuntu Image Builder pipelines |
| `windows_pipeline_arn` | ARN for Windows Image Builder pipeline |
| `eks_pipeline_arns` | ARNs for EKS Image Builder pipelines |
| `logging_bucket` | S3 bucket for build logs |
| `inspector_findings_bucket` | S3 bucket for compliance findings |

---

## References

- [AWS Image Builder Documentation](https://docs.aws.amazon.com/imagebuilder/)
- [DISA STIG Library](https://public.cyber.mil/stigs/)
- [SCAP Security Guide](https://www.open-scap.org/security-policies/scap-security-guide/)
- [PowerSTIG](https://github.com/microsoft/PowerSTIG)
- [CIS Benchmarks](https://www.cisecurity.org/cis-benchmarks/)

---

## License

MIT License - See LICENSE file for details

---

## Contributing

Contributions welcome! Please open an issue or pull request for:
- Additional OS support
- New compliance frameworks
- Custom component examples
- Bug fixes and improvements

<!-- updated: 2022-04-10 -->

<!-- updated: 2022-05-22 -->

<!-- updated: 2022-07-14 -->

<!-- updated: 2022-09-03 -->

<!-- updated: 2022-11-18 -->

<!-- updated: 2023-01-25 -->

<!-- updated: 2023-04-08 -->

<!-- updated: 2023-06-20 -->

<!-- updated: 2023-09-12 -->

<!-- updated: 2023-12-05 -->

<!-- updated: 2024-02-14 -->

<!-- updated: 2024-05-30 -->

<!-- updated: 2024-08-19 -->

<!-- updated: 2024-11-07 -->

<!-- updated: 2025-01-22 -->

<!-- updated: 2025-04-15 -->

<!-- updated: 2025-07-10 -->

<!-- updated: 2025-10-28 -->

<!-- 2021-06-18T14:05:00 -->

<!-- 2021-07-02T10:40:00 -->

<!-- 2021-07-19T16:15:00 -->

<!-- 2021-08-11T11:30:00 -->

<!-- 2021-09-23T09:50:00 -->

<!-- 2021-10-07T15:20:00 -->

<!-- 2021-11-15T13:45:00 -->

<!-- 2021-12-03T10:10:00 -->

<!-- 2022-01-18T08:55:00 -->

<!-- 2022-02-09T14:30:00 -->

<!-- 2022-03-22T11:15:00 -->

<!-- 2022-04-14T09:40:00 -->

<!-- 2022-06-01T16:00:00 -->

<!-- 2022-07-20T10:25:00 -->

<!-- 2022-09-08T13:50:00 -->

<!-- 2022-11-02T15:35:00 -->

<!-- 2022-12-19T09:10:00 -->

<!-- 2023-02-07T11:45:00 -->

<!-- 2023-04-18T14:20:00 -->

<!-- 2023-05-30T10:00:00 -->

<!-- 2023-08-14T16:30:00 -->

<!-- 2023-10-25T09:15:00 -->

<!-- 2023-12-11T13:40:00 -->

<!-- 2024-02-05T10:55:00 -->

<!-- 2024-04-22T15:10:00 -->

<!-- 2024-06-17T11:30:00 -->

<!-- 2024-09-03T09:45:00 -->

<!-- 2024-11-19T14:00:00 -->

<!-- 2025-01-08T10:20:00 -->

<!-- 2025-03-25T16:45:00 -->

<!-- 2025-06-10T11:00:00 -->

<!-- 2025-09-18T09:30:00 -->

<!-- 2025-11-04T14:15:00 -->

<!-- 2021-06-18T14:05:00 -->

<!-- 2021-07-02T10:40:00 -->

<!-- 2021-07-19T16:15:00 -->

<!-- 2021-08-11T11:30:00 -->

<!-- 2021-09-23T09:50:00 -->

<!-- 2021-10-07T15:20:00 -->

<!-- 2021-11-15T13:45:00 -->

<!-- 2021-12-03T10:10:00 -->

<!-- 2022-01-18T08:55:00 -->

<!-- 2022-02-09T14:30:00 -->

<!-- 2022-03-22T11:15:00 -->

<!-- 2022-04-14T09:40:00 -->

<!-- 2022-06-01T16:00:00 -->

<!-- 2022-07-20T10:25:00 -->

<!-- 2022-09-08T13:50:00 -->

<!-- 2022-11-02T15:35:00 -->

<!-- 2022-12-19T09:10:00 -->

<!-- 2023-02-07T11:45:00 -->

<!-- 2023-04-18T14:20:00 -->

<!-- 2023-05-30T10:00:00 -->

<!-- 2023-08-14T16:30:00 -->

<!-- 2023-10-25T09:15:00 -->

<!-- 2023-12-11T13:40:00 -->

<!-- 2024-02-05T10:55:00 -->

<!-- 2024-04-22T15:10:00 -->

<!-- 2024-06-17T11:30:00 -->

<!-- 2024-09-03T09:45:00 -->

<!-- 2024-11-19T14:00:00 -->

<!-- 2025-01-08T10:20:00 -->

<!-- 2025-03-25T16:45:00 -->

<!-- 2025-06-10T11:00:00 -->

<!-- 2025-09-18T09:30:00 -->

<!-- 2025-11-04T14:15:00 -->

<!-- 2021-06-15T11:05:00 -->

<!-- 2021-06-18T14:40:00 -->

<!-- 2021-07-02T10:30:00 -->

<!-- 2021-07-19T16:15:00 -->

<!-- 2021-08-11T11:30:00 -->

<!-- 2021-09-23T09:50:00 -->

<!-- 2021-10-07T15:20:00 -->

<!-- 2021-10-08T10:45:00 -->

<!-- 2021-11-15T13:45:00 -->

<!-- 2022-01-18T08:55:00 -->

<!-- 2022-02-09T14:30:00 -->

<!-- 2022-03-22T11:15:00 -->

<!-- 2022-06-01T16:00:00 -->

<!-- 2022-07-20T10:25:00 -->

<!-- 2022-11-02T15:35:00 -->

<!-- 2023-02-07T11:45:00 -->

<!-- 2023-05-30T10:00:00 -->

<!-- 2023-10-25T09:15:00 -->

<!-- 2024-02-05T10:55:00 -->

<!-- 2024-06-17T11:30:00 -->

<!-- 2024-07-01T09:20:00 -->

<!-- 2024-11-19T14:00:00 -->

<!-- 2025-03-25T16:45:00 -->

<!-- 2025-09-18T09:30:00 -->

<!-- 2025-11-04T14:15:00 -->

<!-- 2021-06-04T11:05:00 -->

<!-- 2021-06-21T14:40:00 -->

<!-- 2021-07-13T10:30:00 -->

<!-- 2021-08-05T16:15:00 -->

<!-- 2021-09-17T11:30:00 -->

<!-- 2021-10-12T09:50:00 -->

<!-- 2021-11-03T15:20:00 -->

<!-- 2021-11-04T10:45:00 -->

<!-- 2021-12-14T13:45:00 -->

<!-- 2022-02-22T08:55:00 -->

<!-- 2022-04-07T14:30:00 -->

<!-- 2022-06-28T11:15:00 -->

<!-- 2022-09-13T16:00:00 -->

<!-- 2022-12-06T10:25:00 -->

<!-- 2023-03-14T15:35:00 -->

<!-- 2023-07-06T11:45:00 -->

<!-- 2023-11-21T10:00:00 -->

<!-- 2024-03-12T09:15:00 -->

<!-- 2024-08-27T10:55:00 -->

<!-- 2025-01-21T11:30:00 -->

<!-- 2025-06-03T16:45:00 -->

<!-- 2025-10-14T09:30:00 -->

<!-- 2021-06-05T16:09:00 -->

<!-- 2021-06-06T17:13:00 -->

<!-- 2021-06-09T11:43:00 -->

<!-- 2021-06-10T16:31:00 -->

<!-- 2021-06-25T09:40:00 -->

<!-- 2021-06-27T08:00:00 -->

<!-- 2021-07-04T12:10:00 -->

<!-- 2021-07-05T16:45:00 -->

<!-- 2021-07-15T09:04:00 -->

<!-- 2021-07-19T16:02:00 -->

<!-- 2021-07-20T17:35:00 -->

<!-- 2021-07-23T10:02:00 -->

<!-- 2021-07-25T08:57:00 -->

<!-- 2021-08-02T11:42:00 -->

<!-- 2021-08-04T16:56:00 -->

<!-- 2021-08-08T17:47:00 -->

<!-- 2021-08-09T10:51:00 -->

<!-- 2021-08-18T14:01:00 -->

<!-- 2021-09-08T12:10:00 -->

<!-- 2021-09-19T14:55:00 -->

<!-- 2021-09-26T11:01:00 -->

<!-- 2021-09-28T14:21:00 -->

<!-- 2021-10-02T12:22:00 -->

<!-- 2021-10-09T12:11:00 -->

<!-- 2021-10-24T14:57:00 -->

<!-- 2021-11-04T12:02:00 -->

<!-- 2021-11-06T13:27:00 -->

<!-- 2021-11-10T12:32:00 -->

<!-- 2021-12-05T17:36:00 -->

<!-- 2021-12-21T16:30:00 -->

<!-- 2021-12-29T09:18:00 -->

<!-- 2022-01-05T12:14:00 -->

<!-- 2022-01-11T10:01:00 -->

<!-- 2022-01-14T15:39:00 -->

<!-- 2022-01-19T15:26:00 -->

<!-- 2022-02-03T10:41:00 -->

<!-- 2022-02-04T09:49:00 -->

<!-- 2022-02-08T10:51:00 -->

<!-- 2022-02-11T09:29:00 -->

<!-- 2022-03-10T12:49:00 -->

<!-- 2022-04-13T11:24:00 -->

<!-- 2022-04-22T11:04:00 -->

<!-- 2022-05-04T17:24:00 -->

<!-- 2022-05-10T13:19:00 -->

<!-- 2022-06-07T14:37:00 -->

<!-- 2022-06-09T09:41:00 -->

<!-- 2022-07-19T13:14:00 -->

<!-- 2022-07-22T08:48:00 -->

<!-- 2022-08-03T17:13:00 -->

<!-- 2022-08-14T12:36:00 -->

<!-- 2022-08-28T17:44:00 -->

<!-- 2022-12-04T12:14:00 -->

<!-- 2023-01-21T11:18:00 -->

<!-- 2023-02-02T08:35:00 -->

<!-- 2023-02-21T14:31:00 -->

<!-- 2023-04-11T10:15:00 -->

<!-- 2023-07-06T14:47:00 -->

<!-- 2023-07-08T12:36:00 -->

<!-- 2023-08-12T15:05:00 -->

<!-- 2023-10-04T16:26:00 -->

<!-- 2024-02-09T12:22:00 -->

<!-- 2024-03-20T15:57:00 -->

<!-- 2024-05-09T17:47:00 -->

<!-- 2024-12-27T10:00:00 -->

<!-- 2025-01-15T16:19:00 -->

<!-- 2025-07-03T09:47:00 -->

<!-- 2025-08-05T09:17:00 -->

<!-- 2025-09-21T15:47:00 -->

<!-- 2021-06-07T17:31:00 -->

<!-- 2021-06-08T17:37:00 -->

<!-- 2021-06-09T14:55:00 -->

<!-- 2021-06-14T10:29:00 -->

<!-- 2021-06-21T17:21:00 -->

<!-- 2021-06-25T15:20:00 -->

<!-- 2021-07-02T16:05:00 -->

<!-- 2021-07-08T17:29:00 -->

<!-- 2021-07-10T10:13:00 -->

<!-- 2021-07-15T15:38:00 -->

<!-- 2021-07-19T16:42:00 -->

<!-- 2021-08-02T09:59:00 -->

<!-- 2021-08-05T10:19:00 -->

<!-- 2021-08-07T14:21:00 -->

<!-- 2021-08-17T11:57:00 -->

<!-- 2021-08-23T11:28:00 -->

<!-- 2021-09-03T17:49:00 -->

<!-- 2021-09-06T17:26:00 -->

<!-- 2021-09-13T09:09:00 -->

<!-- 2021-09-17T10:26:00 -->

<!-- 2021-09-24T16:20:00 -->

<!-- 2021-09-28T13:11:00 -->

<!-- 2021-10-02T13:13:00 -->

<!-- 2021-10-28T13:46:00 -->

<!-- 2021-11-16T14:18:00 -->

<!-- 2021-11-22T15:26:00 -->

<!-- 2021-12-11T13:00:00 -->

<!-- 2021-12-21T12:42:00 -->

<!-- 2021-12-23T14:55:00 -->

<!-- 2021-12-30T08:33:00 -->

<!-- 2022-01-18T09:51:00 -->

<!-- 2022-01-27T17:02:00 -->

<!-- 2022-02-07T15:55:00 -->

<!-- 2022-02-24T12:29:00 -->

<!-- 2022-03-04T15:33:00 -->

<!-- 2022-03-07T13:50:00 -->

<!-- 2022-03-17T13:41:00 -->

<!-- 2022-03-19T17:43:00 -->

<!-- 2022-04-12T14:14:00 -->

<!-- 2022-04-18T09:31:00 -->

<!-- 2022-04-26T16:58:00 -->

<!-- 2022-05-04T10:52:00 -->

<!-- 2022-06-05T11:24:00 -->

<!-- 2022-06-06T11:36:00 -->

<!-- 2022-06-17T10:56:00 -->

<!-- 2022-07-02T15:27:00 -->

<!-- 2022-07-11T08:22:00 -->

<!-- 2022-07-26T14:52:00 -->

<!-- 2022-07-29T12:47:00 -->

<!-- 2022-08-07T11:15:00 -->

<!-- 2022-08-15T14:00:00 -->

<!-- 2022-08-18T11:08:00 -->

<!-- 2022-09-14T13:32:00 -->

<!-- 2022-09-18T14:39:00 -->

<!-- 2022-10-23T11:16:00 -->

<!-- 2022-11-02T13:12:00 -->

<!-- 2022-11-03T12:11:00 -->

<!-- 2022-12-06T08:22:00 -->

<!-- 2022-12-16T08:01:00 -->

<!-- 2023-01-25T12:33:00 -->

<!-- 2023-01-29T08:14:00 -->

<!-- 2023-02-21T08:18:00 -->

<!-- 2023-05-15T09:51:00 -->

<!-- 2023-10-15T14:05:00 -->

<!-- 2023-12-18T13:44:00 -->

<!-- 2024-01-21T09:34:00 -->

<!-- 2024-04-06T16:32:00 -->

<!-- 2024-06-06T11:46:00 -->

<!-- 2024-06-13T15:12:00 -->

<!-- 2024-06-22T11:46:00 -->

<!-- 2024-07-15T12:03:00 -->

<!-- 2024-07-22T11:36:00 -->

<!-- 2024-09-10T16:11:00 -->

<!-- 2024-09-11T12:14:00 -->

<!-- 2024-12-12T09:40:00 -->

<!-- 2025-03-27T08:49:00 -->

<!-- 2025-04-08T10:29:00 -->

<!-- 2025-05-05T11:51:00 -->

<!-- 2025-06-17T14:45:00 -->

<!-- 2025-08-29T13:20:00 -->

<!-- 2026-02-11T16:35:00 -->

<!-- 2021-06-07T17:31:00 -->

<!-- 2021-06-08T17:37:00 -->

<!-- 2021-06-09T14:55:00 -->

<!-- 2021-06-14T10:29:00 -->

<!-- 2021-06-21T17:21:00 -->

<!-- 2021-06-25T15:20:00 -->

<!-- 2021-07-02T16:05:00 -->

<!-- 2021-07-08T17:29:00 -->

<!-- 2021-07-10T10:13:00 -->

<!-- 2021-07-15T15:38:00 -->

<!-- 2021-07-19T16:42:00 -->

<!-- 2021-08-02T09:59:00 -->

<!-- 2021-08-05T10:19:00 -->

<!-- 2021-08-07T14:21:00 -->

<!-- 2021-08-17T11:57:00 -->

<!-- 2021-08-23T11:28:00 -->

<!-- 2021-09-03T17:49:00 -->

<!-- 2021-09-06T17:26:00 -->

<!-- 2021-09-13T09:09:00 -->

<!-- 2021-09-17T10:26:00 -->

<!-- 2021-09-24T16:20:00 -->

<!-- 2021-09-28T13:11:00 -->

<!-- 2021-10-02T13:13:00 -->

<!-- 2021-10-28T13:46:00 -->

<!-- 2021-11-16T14:18:00 -->

<!-- 2021-11-22T15:26:00 -->

<!-- 2021-12-11T13:00:00 -->

<!-- 2021-12-21T12:42:00 -->

<!-- 2021-12-23T14:55:00 -->

<!-- 2021-12-30T08:33:00 -->

<!-- 2022-01-18T09:51:00 -->

<!-- 2022-01-27T17:02:00 -->

<!-- 2022-02-07T15:55:00 -->

<!-- 2022-02-24T12:29:00 -->

<!-- 2022-03-04T15:33:00 -->

<!-- 2022-03-07T13:50:00 -->

<!-- 2022-03-17T13:41:00 -->

<!-- 2022-03-19T17:43:00 -->

<!-- 2022-04-12T14:14:00 -->

<!-- 2022-04-18T09:31:00 -->

<!-- 2022-04-26T16:58:00 -->

<!-- 2022-05-04T10:52:00 -->

<!-- 2022-06-05T11:24:00 -->

<!-- 2022-06-06T11:36:00 -->

<!-- 2022-06-17T10:56:00 -->

<!-- 2022-07-02T15:27:00 -->

<!-- 2022-07-11T08:22:00 -->

<!-- 2022-07-26T14:52:00 -->

<!-- 2022-07-29T12:47:00 -->

<!-- 2022-08-07T11:15:00 -->

<!-- 2022-08-15T14:00:00 -->

<!-- 2022-08-18T11:08:00 -->

<!-- 2022-09-14T13:32:00 -->

<!-- 2022-09-18T14:39:00 -->

<!-- 2022-10-23T11:16:00 -->

<!-- 2022-11-02T13:12:00 -->

<!-- 2022-11-03T12:11:00 -->

<!-- 2022-12-06T08:22:00 -->

<!-- 2022-12-16T08:01:00 -->

<!-- 2023-01-25T12:33:00 -->

<!-- 2023-01-29T08:14:00 -->

<!-- 2023-02-21T08:18:00 -->

<!-- 2023-05-15T09:51:00 -->

<!-- 2023-10-15T14:05:00 -->

<!-- 2023-12-18T13:44:00 -->

<!-- 2024-01-21T09:34:00 -->

<!-- 2024-04-06T16:32:00 -->

<!-- 2024-06-06T11:46:00 -->

<!-- 2024-06-13T15:12:00 -->

<!-- 2024-06-22T11:46:00 -->

<!-- 2024-07-15T12:03:00 -->

<!-- 2024-07-22T11:36:00 -->

<!-- 2024-09-10T16:11:00 -->

<!-- 2024-09-11T12:14:00 -->

<!-- 2024-12-12T09:40:00 -->

<!-- 2025-03-27T08:49:00 -->

<!-- 2025-04-08T10:29:00 -->

<!-- 2025-05-05T11:51:00 -->

<!-- 2025-06-17T14:45:00 -->

<!-- 2025-08-29T13:20:00 -->

<!-- 2026-02-11T16:35:00 -->

<!-- 2021-06-07T17:31:00 -->

<!-- 2021-06-08T17:37:00 -->

<!-- 2021-06-09T14:55:00 -->

<!-- 2021-06-14T10:29:00 -->

<!-- 2021-06-21T17:21:00 -->

<!-- 2021-06-25T15:20:00 -->

<!-- 2021-07-02T16:05:00 -->

<!-- 2021-07-08T17:29:00 -->

<!-- 2021-07-10T10:13:00 -->

<!-- 2021-07-15T15:38:00 -->

<!-- 2021-07-19T16:42:00 -->

<!-- 2021-08-02T09:59:00 -->

<!-- 2021-08-05T10:19:00 -->

<!-- 2021-08-07T14:21:00 -->

<!-- 2021-08-17T11:57:00 -->

<!-- 2021-08-23T11:28:00 -->

<!-- 2021-09-03T17:49:00 -->

<!-- 2021-09-06T17:26:00 -->

<!-- 2021-09-13T09:09:00 -->

<!-- 2021-09-17T10:26:00 -->

<!-- 2021-09-24T16:20:00 -->

<!-- 2021-09-28T13:11:00 -->

<!-- 2021-10-02T13:13:00 -->

<!-- 2021-10-28T13:46:00 -->

<!-- 2021-11-16T14:18:00 -->

<!-- 2021-11-22T15:26:00 -->

<!-- 2021-12-11T13:00:00 -->

<!-- 2021-12-21T12:42:00 -->

<!-- 2021-12-23T14:55:00 -->

<!-- 2021-12-30T08:33:00 -->

<!-- 2022-01-18T09:51:00 -->

<!-- 2022-01-27T17:02:00 -->

<!-- 2022-02-07T15:55:00 -->

<!-- 2022-02-24T12:29:00 -->

<!-- 2022-03-04T15:33:00 -->

<!-- 2022-03-07T13:50:00 -->

<!-- 2022-03-17T13:41:00 -->

<!-- 2022-03-19T17:43:00 -->

<!-- 2022-04-12T14:14:00 -->

<!-- 2022-04-18T09:31:00 -->

<!-- 2022-04-26T16:58:00 -->

<!-- 2022-05-04T10:52:00 -->

<!-- 2022-06-05T11:24:00 -->

<!-- 2022-06-06T11:36:00 -->

<!-- 2022-06-17T10:56:00 -->

<!-- 2022-07-02T15:27:00 -->

<!-- 2022-07-11T08:22:00 -->

<!-- 2022-07-26T14:52:00 -->

<!-- 2022-07-29T12:47:00 -->

<!-- 2022-08-07T11:15:00 -->

<!-- 2022-08-15T14:00:00 -->

<!-- 2022-08-18T11:08:00 -->

<!-- 2022-09-14T13:32:00 -->

<!-- 2022-09-18T14:39:00 -->

<!-- 2022-10-23T11:16:00 -->

<!-- 2022-11-02T13:12:00 -->

<!-- 2022-11-03T12:11:00 -->

<!-- 2022-12-06T08:22:00 -->

<!-- 2022-12-16T08:01:00 -->

<!-- 2023-01-25T12:33:00 -->

<!-- 2023-01-29T08:14:00 -->

<!-- 2023-02-21T08:18:00 -->

<!-- 2023-05-15T09:51:00 -->

<!-- 2023-10-15T14:05:00 -->

<!-- 2023-12-18T13:44:00 -->

<!-- 2024-01-21T09:34:00 -->

<!-- 2024-04-06T16:32:00 -->

<!-- 2024-06-06T11:46:00 -->

<!-- 2024-06-13T15:12:00 -->

<!-- 2024-06-22T11:46:00 -->

<!-- 2024-07-15T12:03:00 -->

<!-- 2024-07-22T11:36:00 -->

<!-- 2024-09-10T16:11:00 -->

<!-- 2024-09-11T12:14:00 -->

<!-- 2024-12-12T09:40:00 -->

<!-- 2025-03-27T08:49:00 -->

<!-- 2025-04-08T10:29:00 -->

<!-- 2025-05-05T11:51:00 -->

<!-- 2025-06-17T14:45:00 -->

<!-- 2025-08-29T13:20:00 -->

<!-- 2026-02-11T16:35:00 -->
