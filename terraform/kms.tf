resource "aws_kms_key" "ami_encryption" {
  description         = "KMS CMK for Image Builder AMI encryption"
  enable_key_rotation = true

  policy = jsonencode({
    "Version" : "2012-10-17",
    "Statement" : [

      {
        "Sid" : "EnableRootAccount",
        "Effect" : "Allow",
        "Principal" : {
          "AWS" : "arn:aws-us-gov:iam::456789012345:root"
        },
        "Action" : "kms:*",
        "Resource" : "*"
      },

      {
        "Sid" : "AllowCrossAccountAMIUsage",
        "Effect" : "Allow",
        "Principal" : {
          "AWS" : [
            "arn:aws-us-gov:iam::411676761761:root",
            "arn:aws-us-gov:iam::411659030366:root",
            "arn:aws-us-gov:iam::411676188567:root",
            "arn:aws-us-gov:iam::345678901234:root",
            "arn:aws-us-gov:iam::234567890123:root",
            "arn:aws-us-gov:iam::123456789012:root"
          ]
        },
        "Action" : [
          "kms:Decrypt",
          "kms:DescribeKey",
          "kms:ReEncrypt*",
          "kms:GenerateDataKey*",
          "kms:CreateGrant"
        ],
        "Resource" : "*"
      },

      {
        "Sid" : "AllowEC2AndImageBuilder",
        "Effect" : "Allow",
        "Principal" : {
          "Service" : [
            "ec2.amazonaws.com",
            "imagebuilder.amazonaws.com"
          ]
        },
        "Action" : [
          "kms:Encrypt",
          "kms:Decrypt",
          "kms:ReEncrypt*",
          "kms:GenerateDataKey*",
          "kms:DescribeKey",
          "kms:CreateGrant"
        ],
        "Resource" : "*",
        "Condition" : {
          "Bool" : {
            "kms:GrantIsForAWSResource" : "true"
          }
        }
      },

      {
        "Sid" : "AllowAutoScalingServiceLinkedRole",
        "Effect" : "Allow",
        "Principal" : {
          "AWS" : "arn:aws-us-gov:iam::456789012345:role/aws-service-role/autoscaling.amazonaws.com/AWSServiceRoleForAutoScaling"
        },
        "Action" : [
          "kms:Decrypt",
          "kms:DescribeKey",
          "kms:Encrypt",
          "kms:GenerateDataKey*",
          "kms:ReEncrypt*"
        ],
        "Resource" : "*"
      },

      {
        "Sid" : "AllowAutoScalingToCreateGrant",
        "Effect" : "Allow",
        "Principal" : {
          "AWS" : "arn:aws-us-gov:iam::456789012345:role/aws-service-role/autoscaling.amazonaws.com/AWSServiceRoleForAutoScaling"
        },
        "Action" : "kms:CreateGrant",
        "Resource" : "*",
        "Condition" : {
          "Bool" : {
            "kms:GrantIsForAWSResource" : "true"
          }
        }
      },

      {
        "Sid" : "AllowEC2ViaService",
        "Effect" : "Allow",
        "Principal" : {
          "AWS" : "*"
        },
        "Action" : "kms:*",
        "Resource" : "*",
        "Condition" : {
          "StringEquals" : {
            "kms:CallerAccount" : "456789012345",
            "kms:ViaService" : "ec2.us-east-1.amazonaws.com"
          }
        }
      }

    ]
    }
  )

  tags = merge(local.common_tags, {
    Name = "golden-ami-image-builder-ami-kms"
  })
}

resource "aws_kms_alias" "ami_encryption_alias" {
  name          = "alias/imagebuilder/ami"
  target_key_id = aws_kms_key.ami_encryption.key_id
}

