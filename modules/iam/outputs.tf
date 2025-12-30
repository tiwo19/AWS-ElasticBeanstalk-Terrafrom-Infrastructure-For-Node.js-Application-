#--------------------------------------------------------------
# IAM Module - Outputs
#--------------------------------------------------------------

#--------------------------------------------------------------
# EC2 Role Outputs
#--------------------------------------------------------------
output "eb_ec2_role_arn" {
  description = "ARN of the Elastic Beanstalk EC2 IAM role"
  value       = aws_iam_role.eb_ec2_role.arn
}

output "eb_ec2_role_name" {
  description = "Name of the Elastic Beanstalk EC2 IAM role"
  value       = aws_iam_role.eb_ec2_role.name
}

output "eb_ec2_role_id" {
  description = "Unique ID of the Elastic Beanstalk EC2 IAM role"
  value       = aws_iam_role.eb_ec2_role.unique_id
}

#--------------------------------------------------------------
# Instance Profile Outputs
#--------------------------------------------------------------
output "eb_instance_profile_arn" {
  description = "ARN of the Elastic Beanstalk instance profile"
  value       = aws_iam_instance_profile.eb_instance_profile.arn
}

output "eb_instance_profile_name" {
  description = "Name of the Elastic Beanstalk instance profile"
  value       = aws_iam_instance_profile.eb_instance_profile.name
}

output "eb_instance_profile_id" {
  description = "Unique ID of the Elastic Beanstalk instance profile"
  value       = aws_iam_instance_profile.eb_instance_profile.unique_id
}

#--------------------------------------------------------------
# Service Role Outputs
#--------------------------------------------------------------
output "eb_service_role_arn" {
  description = "ARN of the Elastic Beanstalk service role"
  value       = aws_iam_role.eb_service_role.arn
}

output "eb_service_role_name" {
  description = "Name of the Elastic Beanstalk service role"
  value       = aws_iam_role.eb_service_role.name
}

#--------------------------------------------------------------
# Policy ARNs
#--------------------------------------------------------------
output "s3_access_policy_arn" {
  description = "ARN of the S3 access policy (null if no S3 buckets configured)"
  value       = length(aws_iam_policy.s3_access) > 0 ? aws_iam_policy.s3_access[0].arn : null
}

output "rds_access_policy_arn" {
  description = "ARN of the RDS access policy (null if RDS IAM auth disabled)"
  value       = length(aws_iam_policy.rds_access) > 0 ? aws_iam_policy.rds_access[0].arn : null
}

output "cloudwatch_logs_policy_arn" {
  description = "ARN of the CloudWatch logs policy"
  value       = aws_iam_policy.cloudwatch_logs.arn
}

output "ssm_policy_arn" {
  description = "ARN of the SSM Parameter Store access policy"
  value       = aws_iam_policy.ssm_policy.arn
}

#--------------------------------------------------------------
# Summary Output (useful for debugging)
#--------------------------------------------------------------
output "iam_summary" {
  description = "Summary of IAM resources created by this module"
  value = {
    environment          = var.environment
    ec2_role_name        = aws_iam_role.eb_ec2_role.name
    service_role_name    = aws_iam_role.eb_service_role.name
    instance_profile     = aws_iam_instance_profile.eb_instance_profile.name
    s3_access_enabled    = length(var.s3_bucket_arns) > 0
    rds_iam_auth_enabled = var.enable_rds_iam_auth
    worker_tier_enabled  = var.create_eb_worker_role
  }
}
