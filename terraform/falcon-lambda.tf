resource "aws_iam_role" "falcon_lambda_role" {
  name = "falcon-sensor-download-lambda-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = "lambda.amazonaws.com"
        }
        Action = "sts:AssumeRole"
      }
    ]
  })
  tags = merge(local.common_tags)
}

resource "aws_iam_policy" "falcon_lambda_policy" {
  name = "falcon-sensor-download-policy"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:PutLogEvents"
        ]
        Resource = "*"
      },
      {
        Effect = "Allow"
        Action = [
          "ssm:GetParameter"
        ]
        Resource = "arn:aws-us-gov:ssm:${data.aws_region.current.id}:${data.aws_caller_identity.current.account_id}:parameter/crowdstrike/*"
      },
      {
        Effect = "Allow"
        Action = [
          "s3:PutObject",
          "s3:GetObject",
          "s3:DeleteObject",
          "s3:ListBucket",
          "s3:CopyObject"
        ]
        Resource = [
          aws_s3_bucket.falcon_sensors.arn,
          "${aws_s3_bucket.falcon_sensors.arn}/*"
        ]
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "falcon_lambda_attach" {
  role       = aws_iam_role.falcon_lambda_role.name
  policy_arn = aws_iam_policy.falcon_lambda_policy.arn
}



# Package Lambda deployment package (you’ll need to zip your script)
resource "aws_lambda_function" "falcon_sensor_lambda" {
  function_name = "falcon-sensor-downloader"
  role          = aws_iam_role.falcon_lambda_role.arn
  handler       = "download_falcon_sensors.lambda_handler"
  runtime       = "python3.11"

  # Path to your zip file created from scripts/download_falcon_sensors.py
  filename         = "${path.module}/../scripts/lambda_function.zip"
  source_code_hash = filebase64sha256("${path.module}/../scripts/lambda_function.zip")

  timeout     = 900
  memory_size = 512
  tags        = merge(local.common_tags)

}

# Optional: Schedule Lambda every day at 2AM UTC
resource "aws_cloudwatch_event_rule" "falcon_schedule" {
  name                = "falcon-sensor-schedule"
  description         = "Daily run to download Falcon sensor"
  schedule_expression = "cron(0 2 * * ? *)"
  tags                = merge(local.common_tags)

}

resource "aws_cloudwatch_event_target" "falcon_schedule_target" {
  rule      = aws_cloudwatch_event_rule.falcon_schedule.name
  target_id = "falcon-sensor-lambda"
  arn       = aws_lambda_function.falcon_sensor_lambda.arn
}

resource "aws_lambda_permission" "allow_eventbridge" {
  statement_id  = "AllowExecutionFromEventBridge"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.falcon_sensor_lambda.function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.falcon_schedule.arn
}

########################
# Falcon Sensors S3 Bucket
########################
resource "aws_s3_bucket" "falcon_sensors" {
  bucket        = "falcon-sensors-downloader"


  tags = merge(local.common_tags, {
    Name = "falcon-sensors-downloader"
  })
}

########################
# Public Access Block
########################
resource "aws_s3_bucket_public_access_block" "falcon_sensors" {
  bucket                  = aws_s3_bucket.falcon_sensors.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

########################
# Server-Side Encryption
########################
resource "aws_s3_bucket_server_side_encryption_configuration" "falcon_sensors" {
  bucket = aws_s3_bucket.falcon_sensors.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

########################
# Bucket Versioning
########################
resource "aws_s3_bucket_versioning" "falcon_sensors" {
  bucket = aws_s3_bucket.falcon_sensors.id

  versioning_configuration {
    status = "Enabled"
  }
}

########################
# Bucket Policy – Enforce TLS
########################
resource "aws_s3_bucket_policy" "falcon_sensors" {
  bucket = aws_s3_bucket.falcon_sensors.id

  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Sid       = "DenyInsecureTransport"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource = [
          aws_s3_bucket.falcon_sensors.arn,
          "${aws_s3_bucket.falcon_sensors.arn}/*"
        ]
        Condition = {
          Bool = {
            "aws:SecureTransport" = "false"
          }
        }
      }
    ]
  })
}