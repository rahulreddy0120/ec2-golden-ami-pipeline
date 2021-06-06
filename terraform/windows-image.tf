########################
# Windows Components
########################
resource "aws_imagebuilder_component" "windows_updates" {
  name     = "golden-ami-windows-updates-component"
  platform = "Windows"
  version  = var.component_version

  data = file("${path.module}/components/windows-updates.yaml")

  lifecycle {
    create_before_destroy = true
  }

  tags = merge(local.common_tags, {
    Purpose = "System-Updates-SSM"
  })
}

resource "aws_imagebuilder_component" "windows_agents" {
  name     = "golden-ami-windows-agents-component"
  platform = "Windows"
  version  = var.component_version

  data = file("${path.module}/components/windows-agents.yaml")

  lifecycle {
    create_before_destroy = true
  }

  tags = merge(local.common_tags, {
    Purpose = "Agents-Installation"
  })
}

resource "aws_imagebuilder_component" "windows_stig_scan" {
  name     = "windows-stig-scan-component"
  platform = "Windows"
  version  = var.component_version

  data = file("${path.module}/components/stig-scan-windows.yaml")

  lifecycle {
    create_before_destroy = true
  }

  tags = merge(local.common_tags, {
    Purpose = "STIG-Compliance-Scanning"
  })
}

########################
# Windows Image Recipe with STIG
########################
resource "aws_imagebuilder_image_recipe" "windows_2022_hardened_recipe" {
  name         = "windows-2022-hardened-recipe"
  description  = "STIG-hardened Windows Server 2022 built from commit ${var.git_commit_sha}"
  version      = var.recipe_version
  parent_image = "ssm:/aws/service/ami-windows-latest/Windows_Server-2022-English-Full-Base"

  # 1. AWS-managed STIG hardening (replaces custom hardening)
  component {
    component_arn = "arn:aws-us-gov:imagebuilder:${data.aws_region.current.name}:aws:component/stig-build-windows/1.0.1"
  }

  # 2. Custom updates and SSM agent setup
  component {
    component_arn = aws_imagebuilder_component.windows_updates.arn
  }

  # 3. Custom agents (CloudWatch, AWS CLI, CrowdStrike Falcon)
  component {
    component_arn = aws_imagebuilder_component.windows_agents.arn
  }

  # 4. PowerSTIG DISA STIG validation
  component {
    component_arn = aws_imagebuilder_component.windows_stig_scan.arn
  }

  lifecycle {
    create_before_destroy = true
    ignore_changes = [
      description # Ignore commit SHA changes to prevent unnecessary rebuilds
    ]
  }

  block_device_mapping {
    device_name = "/dev/sda1" # Windows root volume
    ebs {
      delete_on_termination = true
      encrypted             = true
      volume_type           = "gp3"
      volume_size           = 60
      kms_key_id            = data.aws_kms_key.ebs_default_encryption.arn
    }
  }

  tags = merge(local.common_tags, {
    OS              = "Windows"
    ComplianceLevel = "STIG-High"
  })
}

########################
# Infrastructure Config
########################
resource "aws_imagebuilder_infrastructure_configuration" "windows_2022_infra" {
  name                  = "windows-2022-hardened-infra"
  instance_types        = ["t3.large"] # override if needed
  instance_profile_name = aws_iam_instance_profile.imagebuilder_profile.name
  security_group_ids    = [aws_security_group.windows_image_sg.id]
  subnet_id             = data.aws_subnets.private.ids[0]

  terminate_instance_on_failure = true

  logging {
    s3_logs {
      s3_bucket_name = aws_s3_bucket.imagebuilder_logs_s3.id # reuse shared logs bucket
      s3_key_prefix  = "windows/imagebuilder"
    }
  }

  tags = merge(local.common_tags, {
    OS = "Windows"
  })
}

########################
# Distribution Config
########################

# Local-only distribution (for dry_run = true)
resource "aws_imagebuilder_distribution_configuration" "windows_2022_local" {
  count       = var.dry_run ? 1 : 0
  name        = "windows-2022-hardened-local"
  description = "Local-only distribution for validation (dry_run mode)"

  distribution {
    region = data.aws_region.current.name

    ami_distribution_configuration {
      name        = "windows-2022-hardened-validation-{{ imagebuilder:buildDate }}"
      description = "STIG-hardened Windows Server 2022 AMI - PENDING VALIDATION"
      ami_tags = merge(local.common_tags, {
        OS               = "Windows"
        ComplianceLevel  = "STIG-High"
        ValidationStatus = "pending"
        DryRun           = "true"
      })
    }
  }

  lifecycle {
    create_before_destroy = true
  }

  tags = merge(local.common_tags, {
    OS   = "Windows"
    Mode = "Validation"
  })
}

# Multi-account distribution (for dry_run = false)
resource "aws_imagebuilder_distribution_configuration" "windows_2022_dist" {
  count       = var.dry_run ? 0 : 1
  name        = "windows-2022-hardened-dist"
  description = "Distribution config for STIG-hardened Windows Server 2022 AMIs"

  dynamic "distribution" {
    for_each = local.distribution_regions

    content {
      region = distribution.value

      ami_distribution_configuration {
        name               = "windows-2022-hardened-{{ imagebuilder:buildDate }}"
        description        = "STIG-hardened Windows Server 2022 AMI"
        target_account_ids = var.target_account_ids

        ami_tags = merge(local.common_tags, {
          OS               = "Windows"
          ComplianceLevel  = "STIG-High"
          ValidationStatus = "approved"
          Name             = "windows-2022-stig-${var.component_version}"
        })
      }
    }
  }

  lifecycle {
    create_before_destroy = true
  }

  tags = merge(local.common_tags, {
    OS   = "Windows"
    Mode = "Production"
  })
}

########################
# Image Pipeline
########################
resource "aws_imagebuilder_image_pipeline" "windows_2022_pipeline" {
  name                             = "windows-2022-hardened-pipeline"
  image_recipe_arn                 = aws_imagebuilder_image_recipe.windows_2022_hardened_recipe.arn
  infrastructure_configuration_arn = aws_imagebuilder_infrastructure_configuration.windows_2022_infra.arn
  distribution_configuration_arn   = var.dry_run ? aws_imagebuilder_distribution_configuration.windows_2022_local[0].arn : aws_imagebuilder_distribution_configuration.windows_2022_dist[0].arn

  schedule {
    schedule_expression                = var.build_schedule_cron
    pipeline_execution_start_condition = "EXPRESSION_MATCH_AND_DEPENDENCY_UPDATES_AVAILABLE"
  }

  # Enable Inspector scanning for STIG compliance validation
  image_scanning_configuration {
    image_scanning_enabled = true
  }

  image_tests_configuration {
    image_tests_enabled = true
    timeout_minutes     = 180 # STIG validation takes longer
  }

  status = "ENABLED"

  lifecycle {
    create_before_destroy = true
  }

  tags = merge(local.common_tags, {
    OS                  = "Windows"
    ComplianceFramework = "DISA-STIG"
  })
}
