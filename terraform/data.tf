data "aws_vpc" "selected" {
  id = var.vpc_id
}

# Get private subnets (assuming they are tagged with "Tier = private")
data "aws_subnets" "private" {
  filter {
    name   = "vpc-id"
    values = [var.vpc_id]
  }

  filter {
    name   = "tag:Tier"
    values = ["private"]
  }
}


data "aws_kms_key" "ebs_default_encryption" {
  key_id = "bb93bc89-0fa4-482a-99eb-00e2b42822a6"
}


data "aws_region" "current" {}

data "aws_caller_identity" "current" {}

data "aws_iam_policy" "session_manager_logging" {
  arn = "arn:aws-us-gov:iam::456789012345:policy/example-companylza-SessionManagerLogging"
}

# Get the latest Ubuntu 22.04 LTS AMIs dynamically (more mature, better security coverage)
data "aws_ami" "ubuntu_22_x86_64" {
  most_recent = true
  owners      = ["874634375141"] # Canonical's AWS GovCloud account ID

  filter {
    name   = "name"
    values = ["ubuntu-pro-fips-server/images/hvm-ssd/ubuntu-focal-20.04-amd64-pro-fips-server-*"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }

  filter {
    name   = "architecture"
    values = ["x86_64"]
  }

  filter {
    name   = "state"
    values = ["available"]
  }
}

data "aws_ami" "ubuntu_22_arm64" {
  most_recent = true
  owners      = ["874634375141"] # Canonical's AWS GovCloud account ID

  filter {
    name   = "name"
    values = ["ubuntu-pro-fips-updates-server/images/hvm-ssd/ubuntu-jammy-22.04-arm64-pro-fips-*"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }

  filter {
    name   = "architecture"
    values = ["arm64"]
  }

  filter {
    name   = "state"
    values = ["available"]
  }
}

data "aws_ami" "al2023_eks_x86_64" {
  most_recent = true
  owners      = ["amazon"] # Official AWS GovCloud images

  filter {
    name   = "name"
    values = ["amazon-eks-node-al2023-x86_64-standard-${var.eks_version}*"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }

  filter {
    name   = "architecture"
    values = ["x86_64"]
  }

  filter {
    name   = "state"
    values = ["available"]
  }
}


data "aws_ami" "al2023_eks_arm64" {
  most_recent = true
  owners      = ["amazon"] # Official AWS GovCloud images

  filter {
    name   = "name"
    values = ["amazon-eks-node-al2023-arm64-standard-${var.eks_version}*"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }

  filter {
    name   = "architecture"
    values = ["arm64"]
  }

  filter {
    name   = "state"
    values = ["available"]
  }
}




locals {

  imagebuilder_policies = toset([
    "arn:aws-us-gov:iam::aws:policy/AmazonSSMManagedInstanceCore",
    "arn:aws-us-gov:iam::aws:policy/CloudWatchAgentServerPolicy",
    "arn:aws-us-gov:iam::aws:policy/AmazonEC2ReadOnlyAccess",
    "arn:aws-us-gov:iam::aws:policy/AmazonInspector2ManagedCisPolicy",
    data.aws_iam_policy.session_manager_logging.arn
  ])
  common_tags = {
    Project     = "Golden-AMI"
    Owner       = "Cloud-Foundations"
    Environment = "golden-amis"
  }

  distribution_regions = [
    "us-east-1",
    "us-west-2"
  ]

  architectures = {
    x86_64 = {
      instance_type = "m7i.large"

      # --- Standard Amazon Linux 2023 base ---
      linux_parent_image = "ssm:/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"

      # --- Ubuntu base (using 22.04 LTS for better security patch coverage) ---
      ubuntu_parent_image = data.aws_ami.ubuntu_22_x86_64.id # Ubuntu 22.04 x86_64 (Jammy - mature LTS)

      # --- EKS-Optimized Amazon Linux 2 base (v1.32) ---
      eks_parent_image = data.aws_ami.al2023_eks_x86_64.id
    }

    arm64 = {
      instance_type = "m6g.large"

      # --- Standard Amazon Linux 2023 base ---
      linux_parent_image = "ssm:/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-arm64"

      # --- Ubuntu base (using 22.04 LTS for better security patch coverage) ---
      ubuntu_parent_image = data.aws_ami.ubuntu_22_arm64.id # Ubuntu 22.04 arm64 (Jammy - mature LTS)

      # --- EKS-Optimized Amazon Linux 2 base (v1.32) ---
      eks_parent_image = data.aws_ami.al2023_eks_arm64.id
    }
  }
}