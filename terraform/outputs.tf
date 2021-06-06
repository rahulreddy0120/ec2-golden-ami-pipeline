########################
# STIG Compliance Outputs
########################

output "inspector_findings_bucket" {
  description = "S3 bucket for AWS Inspector STIG findings"
  value       = aws_s3_bucket.inspector_findings.bucket
}

output "inspector_findings_bucket_arn" {
  description = "ARN of the S3 bucket for AWS Inspector STIG findings (use for manual exports)"
  value       = aws_s3_bucket.inspector_findings.arn
}

########################
# Pipeline Outputs
########################

output "al2023_stig_pipelines" {
  description = "AL2023 STIG-hardened image pipeline ARNs"
  value = {
    for arch, pipeline in aws_imagebuilder_image_pipeline.al2023_hardened_pipeline :
    arch => pipeline.arn
  }
}

output "eks_stig_pipelines" {
  description = "EKS STIG-hardened image pipeline ARNs"
  value = {
    for arch, pipeline in aws_imagebuilder_image_pipeline.al2023_eks_hardened_pipeline :
    arch => pipeline.arn
  }
}

output "ubuntu_stig_pipelines" {
  description = "Ubuntu STIG-hardened image pipeline ARNs"
  value = {
    for arch, pipeline in aws_imagebuilder_image_pipeline.ubuntu_hardened_pipeline :
    arch => pipeline.arn
  }
}

output "windows_stig_pipeline" {
  description = "Windows STIG-hardened image pipeline ARN"
  value       = aws_imagebuilder_image_pipeline.windows_2022_pipeline.arn
}

output "falcon_bucket" {
  value = aws_s3_bucket.falcon_sensors.bucket
}

output "falcon_lambda" {
  value = aws_lambda_function.falcon_sensor_lambda.function_name
}

