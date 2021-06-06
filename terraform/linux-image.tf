
########################
# Components
########################
resource "aws_imagebuilder_component" "linux_updates_component" {
  name     = "linux-updates-component"
  platform = "Linux"
  version  = var.component_version

  data = file("${path.module}/components/linux-updates.yaml")

  lifecycle {
    create_before_destroy = true
  }

  tags = merge(local.common_tags, {
    Purpose = "System-Updates-SSM"
  })
}

resource "aws_imagebuilder_component" "linux_agents_component" {
  name     = "linux-agents-component"
  platform = "Linux"
  version  = var.component_version

  data = file("${path.module}/components/linux-agents.yaml")

  lifecycle {
    create_before_destroy = true
  }

  tags = merge(local.common_tags, {
    Purpose = "Agents-Installation"
  })
}

resource "aws_imagebuilder_component" "linux_stig_scan_component" {
  name     = "linux-stig-scan-component"
  platform = "Linux"
  version  = var.component_version

  data = file("${path.module}/components/stig-scan-linux.yaml")

  lifecycle {
    create_before_destroy = true
  }

  tags = merge(local.common_tags, {
    Purpose = "STIG-Compliance-Scanning"
  })
}

# HIGH severity STIG remediation for Amazon Linux 2023
resource "aws_imagebuilder_component" "al2023_stig_high_remediation" {
  name     = "al2023-stig-high-remediation"
  platform = "Linux"
  version  = var.component_version

  data = file("${path.module}/components/stig-high-remediation-al2023.yaml")

  lifecycle {
    create_before_destroy = true
  }

  tags = merge(local.common_tags, {
    Purpose = "STIG-HIGH-Remediation"
  })
}


########################
# 🔹 Recipe per architecture
########################
resource "aws_imagebuilder_image_recipe" "al2023_hardened_recipe" {
  for_each     = local.architectures
  name         = "al2023-linux-hardened-${each.key}-recipe"
  version      = var.recipe_version
  parent_image = each.value.linux_parent_image
  description  = "STIG-hardened AL2023 built from commit ${var.git_commit_sha}"

  # 1. AWS-managed STIG hardening (replaces custom hardening)
  component {
    component_arn = "arn:aws-us-gov:imagebuilder:${data.aws_region.current.name}:aws:component/stig-build-linux/1.0.5"
  }

  # 2. Custom updates and SSM agent setup
  component {
    component_arn = aws_imagebuilder_component.linux_updates_component.arn
  }

  # 3. Custom agents (CloudWatch, AWS CLI, CrowdStrike Falcon)
  component {
    component_arn = aws_imagebuilder_component.linux_agents_component.arn
  }

  # 4. HIGH severity STIG remediation (RPM verification, empty passwords)
  component {
    component_arn = aws_imagebuilder_component.al2023_stig_high_remediation.arn
  }

  # 5. OpenSCAP DISA STIG validation
  component {
    component_arn = aws_imagebuilder_component.linux_stig_scan_component.arn
  }

  lifecycle {
    create_before_destroy = true
    ignore_changes = [
      description # Ignore commit SHA changes to prevent unnecessary rebuilds
    ]
  }

  block_device_mapping {
    device_name = "/dev/xvda"
    ebs {
      delete_on_termination = true
      encrypted             = true
      volume_type           = "gp3"
      volume_size           = 30
      kms_key_id            = data.aws_kms_key.ebs_default_encryption.arn

    }
  }

  tags = merge(local.common_tags, {
    OS              = "Linux"
    ComplianceLevel = "STIG-High"
  })
}

########################
# Shared Infrastructure
########################
resource "aws_imagebuilder_infrastructure_configuration" "al2023_linux_hardened_infra" {

  for_each = local.architectures

  name                  = "al2023-linux-hardened-${each.key}-infra"
  instance_types        = [each.value.instance_type]
  instance_profile_name = aws_iam_instance_profile.imagebuilder_profile.name
  security_group_ids    = [aws_security_group.linux_image_sg.id]
  subnet_id             = data.aws_subnets.private.ids[0]

  terminate_instance_on_failure = true

  logging {
    s3_logs {
      s3_bucket_name = aws_s3_bucket.imagebuilder_logs_s3.id
      s3_key_prefix  = "ami-builds"
    }
  }

  tags = merge(local.common_tags)
}

########################
# Distribution Configs per architecture
########################

# Local-only distribution (for dry_run = true)
resource "aws_imagebuilder_distribution_configuration" "al2023_hardened_local" {
  for_each    = var.dry_run ? local.architectures : {}
  name        = "al2023-linux-hardened-${each.key}-local"
  description = "Local-only distribution for validation (dry_run mode)"

  distribution {
    region = data.aws_region.current.name

    ami_distribution_configuration {
      name        = "al2023-linux-hardened-${each.key}-validation-{{ imagebuilder:buildDate }}"
      description = "STIG-hardened Amazon Linux 2023 AMI (${each.key}) - PENDING VALIDATION"
      ami_tags = merge(local.common_tags, {
        OS               = "Linux"
        Architecture     = each.key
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
    Mode = "Validation"
  })
}

# Multi-account distribution (for dry_run = false)
resource "aws_imagebuilder_distribution_configuration" "al2023_hardened_dist" {
  for_each    = var.dry_run ? {} : local.architectures
  name        = "al2023-linux-hardened-${each.key}-dist"
  description = "Distribution config for STIG-hardened Amazon Linux 2023 ${each.key} AMIs"

  dynamic "distribution" {
    for_each = local.distribution_regions

    content {
      region = distribution.value

      ami_distribution_configuration {
        name               = "al2023-linux-hardened-${each.key}-{{ imagebuilder:buildDate }}"
        description        = "STIG-hardened Amazon Linux 2023 AMI (${each.key})"
        target_account_ids = var.target_account_ids
        ami_tags = merge(local.common_tags, {
          OS               = "Linux"
          Architecture     = each.key
          ComplianceLevel  = "STIG-High"
          ValidationStatus = "approved"
          Name             = "al2023-linux-hardened-${each.key}-${var.component_version}"
        })
      }
    }
  }

  lifecycle {
    create_before_destroy = true
  }

  tags = merge(local.common_tags, {
    Mode = "Production"
  })
}

# 🔹 Pipeline per architecture
resource "aws_imagebuilder_image_pipeline" "al2023_hardened_pipeline" {
  for_each = local.architectures

  name                             = "al2023-linux-hardened-${each.key}-pipeline"
  image_recipe_arn                 = aws_imagebuilder_image_recipe.al2023_hardened_recipe[each.key].arn
  infrastructure_configuration_arn = aws_imagebuilder_infrastructure_configuration.al2023_linux_hardened_infra[each.key].arn
  distribution_configuration_arn   = var.dry_run ? aws_imagebuilder_distribution_configuration.al2023_hardened_local[each.key].arn : aws_imagebuilder_distribution_configuration.al2023_hardened_dist[each.key].arn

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
    ComplianceFramework = "DISA-STIG"
  })
}
