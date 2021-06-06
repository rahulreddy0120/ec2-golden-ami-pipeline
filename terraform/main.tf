########################
# IAM Role & Instance Profile
########################
resource "aws_iam_role" "imagebuilder_role" {
  name = "golden-ami-image-builder-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "ec2.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })

  tags = merge(local.common_tags)
}

resource "aws_iam_instance_profile" "imagebuilder_profile" {
  role = aws_iam_role.imagebuilder_role.name
}

resource "aws_iam_role_policy_attachment" "imagebuilder_policies" {
  for_each   = local.imagebuilder_policies
  role       = aws_iam_role.imagebuilder_role.name
  policy_arn = each.value
}

########################
# Inline IAM policy (Image Builder + STIG)
########################
resource "aws_iam_role_policy" "imagebuilder_component_access" {
  name = "golden-ami-image-builder-policy"
  role = aws_iam_role.imagebuilder_role.id

  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [

      # Image Builder components
      {
        Effect = "Allow",
        Action = [
          "imagebuilder:GetComponent",
          "imagebuilder:GetComponentPolicy",
          "imagebuilder:ListComponents"
        ],
        Resource = [
          "arn:aws-us-gov:imagebuilder:us-east-1:${data.aws_caller_identity.current.account_id}:component/*",
          "arn:aws-us-gov:imagebuilder:us-east-1:aws:component/*"
        ]
      },

      # Image Builder logs + Falcon sensors
      {
        Effect = "Allow",
        Action = [
          "s3:PutObject",
          "s3:GetObject",
          "s3:AbortMultipartUpload"
        ],
        Resource = [
          "${aws_s3_bucket.imagebuilder_logs_s3.arn}/*",
          "${aws_s3_bucket.falcon_sensors.arn}",
          "${aws_s3_bucket.falcon_sensors.arn}/*"
        ]
      },

      {
        Effect = "Allow",
        Action = [
          "s3:ListBucket"
        ],
        Resource = [
          aws_s3_bucket.imagebuilder_logs_s3.arn,
          aws_s3_bucket.falcon_sensors.arn
        ]
      },

      # AWS-managed Image Builder resources (bootstrap scripts)
      {
        Effect = "Allow",
        Action = [
          "s3:GetObject",
          "s3:HeadObject"
        ],
        Resource = "arn:aws-us-gov:s3:::ec2imagebuilder-managed-resources-us-east-1-prod/*"
      },
      {
        Effect = "Allow",
        Action = [
          "s3:ListBucket"
        ],
        Resource = "arn:aws-us-gov:s3:::ec2imagebuilder-managed-resources-us-east-1-prod"
      },

      # Windows Image Builder dependencies
      {
        Effect = "Allow",
        Action = [
          "s3:GetObject",
          "s3:HeadObject"
        ],
        Resource = "arn:aws-us-gov:s3:::aws-windows-downloads-us-east-1-prod/*"
      },
      {
        Effect = "Allow",
        Action = [
          "s3:ListBucket"
        ],
        Resource = "arn:aws-us-gov:s3:::aws-windows-downloads-us-east-1-prod"
      },

      # CrowdStrike SSM parameters
      {
        Effect = "Allow",
        Action = [
          "ssm:GetParameter",
          "ssm:GetParameters"
        ],
        Resource = "arn:aws-us-gov:ssm:us-east-1:${data.aws_caller_identity.current.account_id}:parameter/crowdstrike/*"
      },

      # SSM execution
      {
        Effect = "Allow",
        Action = [
          "ssm:SendCommand",
          "ssm:GetCommandInvocation",
          "ssm:ListCommandInvocations"
        ],
        Resource = [
          "arn:aws-us-gov:ec2:us-east-1:${data.aws_caller_identity.current.account_id}:instance/*",
          "arn:aws-us-gov:ssm:us-east-1::document/AWS-RunShellScript",
          "arn:aws-us-gov:ssm:us-east-1::document/AmazonInspector-ManageAWSAgent"
        ]
      },

      {
        Effect = "Allow",
        Action = [
          "ssm:GetDocument",
          "ssm:DescribeDocument",
          "ssm:ListDocuments"
        ],
        Resource = "arn:aws-us-gov:ssm:us-east-1::document/*"
      },

      # Security Hub import
      {
        Effect = "Allow",
        Action = [
          "securityhub:BatchImportFindings"
        ],
        Resource = "arn:aws-us-gov:securityhub:us-east-1:${data.aws_caller_identity.current.account_id}:hub/default"
      },

      # Inspector findings upload
      {
        Effect = "Allow",
        Action = [
          "s3:PutObject",
          "s3:PutObjectAcl"
        ],
        Resource = "${aws_s3_bucket.inspector_findings.arn}/stig-scans/*"
      },

      {
        Effect = "Allow",
        Action = [
          "sts:GetCallerIdentity"
        ],
        Resource = "*"
      },

      {
        Effect = "Allow",
        Action = [
          "ec2:CreateTags"
        ],
        Resource = "arn:aws-us-gov:ec2:us-east-1:${data.aws_caller_identity.current.account_id}:instance/*"
      },

      # Inspector v2
      {
        Effect = "Allow",
        Action = [
          "inspector2:CreateFindingsReport",
          "inspector2:ListFindings",
          "inspector2:GetFindings",
          "inspector2:TagResource",
          "inspector2:GetFindingsReportStatus",
          "inspector2:DescribeFindings",
          "inspector2:BatchGetFindingDetails"
        ],
        Resource = "*"
      }
    ]
  })
}

########################
# Security Groups
########################
resource "aws_security_group" "linux_image_sg" {
  name        = "golden-ami-linux-sg"
  description = "Allow SSH to builder"
  vpc_id      = var.vpc_id

  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [data.aws_vpc.selected.cidr_block]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(local.common_tags)
}

resource "aws_security_group" "windows_image_sg" {
  name        = "golden-ami-windows-sg"
  description = "Allow RDP to golden AMI builder"
  vpc_id      = var.vpc_id

  ingress {
    from_port   = 3389
    to_port     = 3389
    protocol    = "tcp"
    cidr_blocks = [data.aws_vpc.selected.cidr_block]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(local.common_tags)
}

########################
# S3 Bucket (Image Builder Logs)
########################
resource "aws_s3_bucket" "imagebuilder_logs_s3" {
  bucket        = "golden-ami-image-builder-logs"
  force_destroy = false

  tags = merge(local.common_tags)
}

resource "aws_s3_bucket_public_access_block" "imagebuilder_logs_s3" {
  bucket                  = aws_s3_bucket.imagebuilder_logs_s3.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "imagebuilder_logs_s3" {
  bucket = aws_s3_bucket.imagebuilder_logs_s3.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_versioning" "imagebuilder_logs_s3" {
  bucket = aws_s3_bucket.imagebuilder_logs_s3.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_policy" "imagebuilder_logs_s3" {
  bucket = aws_s3_bucket.imagebuilder_logs_s3.id

  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Sid       = "DenyInsecureTransport",
        Effect    = "Deny",
        Principal = "*",
        Action    = "s3:*",
        Resource = [
          aws_s3_bucket.imagebuilder_logs_s3.arn,
          "${aws_s3_bucket.imagebuilder_logs_s3.arn}/*"
        ],
        Condition = {
          Bool = {
            "aws:SecureTransport" = "false"
          }
        }
      }
    ]
  })
}
