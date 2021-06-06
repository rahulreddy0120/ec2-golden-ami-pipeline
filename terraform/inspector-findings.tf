########################
# S3 Bucket for Inspector STIG Findings
########################
resource "aws_s3_bucket" "inspector_findings" {
  bucket        = "golden-ami-inspector-findings"
  force_destroy = false

  tags = merge(local.common_tags, {
    Purpose = "Inspector-STIG-Findings"
  })
}

resource "aws_s3_bucket_public_access_block" "inspector_findings" {
  bucket                  = aws_s3_bucket.inspector_findings.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "inspector_findings" {
  bucket = aws_s3_bucket.inspector_findings.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_versioning" "inspector_findings" {
  bucket = aws_s3_bucket.inspector_findings.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "inspector_findings" {
  bucket = aws_s3_bucket.inspector_findings.id

  rule {
    id     = "archive-old-findings"
    status = "Enabled"

    transition {
      days          = 90
      storage_class = "GLACIER"
    }

    expiration {
      days = 2555 # 7 years retention for compliance
    }
  }
}

resource "aws_s3_bucket_policy" "inspector_findings" {
  bucket = aws_s3_bucket.inspector_findings.id

  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Sid    = "AllowInspectorToWriteFindings",
        Effect = "Allow",
        Principal = {
          Service = "inspector2.amazonaws.com"
        },
        Action = [
          "s3:PutObject",
          "s3:PutObjectAcl"
        ],
        Resource = "${aws_s3_bucket.inspector_findings.arn}/*",
        Condition = {
          StringEquals = {
            "aws:SourceAccount" = data.aws_caller_identity.current.account_id
          }
        }
      },
      {
        Sid       = "DenyInsecureTransport",
        Effect    = "Deny",
        Principal = "*",
        Action    = "s3:*",
        Resource = [
          aws_s3_bucket.inspector_findings.arn,
          "${aws_s3_bucket.inspector_findings.arn}/*"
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
