#--------------------------------------------------------------
# Elastic Beanstalk Module - Outputs
#--------------------------------------------------------------

#--------------------------------------------------------------
# Application Outputs
#--------------------------------------------------------------

output "application_name" {
  description = "Name of the Elastic Beanstalk application"
  value       = aws_elastic_beanstalk_application.app.name
}

output "application_arn" {
  description = "ARN of the Elastic Beanstalk application"
  value       = aws_elastic_beanstalk_application.app.arn
}

#--------------------------------------------------------------
# Environment Outputs
#--------------------------------------------------------------

output "environment_id" {
  description = "ID of the Elastic Beanstalk environment"
  value       = aws_elastic_beanstalk_environment.env.id
}

output "environment_name" {
  description = "Name of the Elastic Beanstalk environment"
  value       = aws_elastic_beanstalk_environment.env.name
}

output "environment_arn" {
  description = "ARN of the Elastic Beanstalk environment"
  value       = aws_elastic_beanstalk_environment.env.arn
}

output "environment_cname" {
  description = "CNAME of the Elastic Beanstalk environment"
  value       = aws_elastic_beanstalk_environment.env.cname
}

output "environment_endpoint_url" {
  description = "Endpoint URL of the Elastic Beanstalk environment"
  value       = aws_elastic_beanstalk_environment.env.endpoint_url
}

#--------------------------------------------------------------
# Load Balancer Outputs
#--------------------------------------------------------------

output "load_balancer_url" {
  description = "URL of the load balancer (HTTP)"
  value       = "http://${aws_elastic_beanstalk_environment.env.cname}"
}

output "load_balancer_url_https" {
  description = "URL of the load balancer (HTTPS) - only valid if HTTPS is enabled"
  value       = "https://${aws_elastic_beanstalk_environment.env.cname}"
}

output "load_balancers" {
  description = "Load balancer ARNs associated with the environment"
  value       = aws_elastic_beanstalk_environment.env.load_balancers
}

#--------------------------------------------------------------
# Auto Scaling Outputs
#--------------------------------------------------------------

output "autoscaling_groups" {
  description = "Auto Scaling Groups created by the environment"
  value       = aws_elastic_beanstalk_environment.env.autoscaling_groups
}

output "instances" {
  description = "EC2 instances in the environment"
  value       = aws_elastic_beanstalk_environment.env.instances
}

#--------------------------------------------------------------
# Configuration Outputs
#--------------------------------------------------------------

output "tier" {
  description = "Environment tier (WebServer or Worker)"
  value       = aws_elastic_beanstalk_environment.env.tier
}

output "solution_stack_name" {
  description = "Solution stack name (platform version)"
  value       = aws_elastic_beanstalk_environment.env.solution_stack_name
}

output "all_settings" {
  description = "All settings applied to the environment"
  value       = aws_elastic_beanstalk_environment.env.all_settings
  sensitive   = true
}

#--------------------------------------------------------------
# App Version Bucket Outputs
#--------------------------------------------------------------

output "app_version_bucket_name" {
  description = "S3 bucket name for application versions (if created)"
  value       = var.create_app_version_bucket ? aws_s3_bucket.app_versions[0].bucket : null
}

output "app_version_bucket_arn" {
  description = "S3 bucket ARN for application versions (if created)"
  value       = var.create_app_version_bucket ? aws_s3_bucket.app_versions[0].arn : null
}

#--------------------------------------------------------------
# Deployment Information
#--------------------------------------------------------------

output "deployment_info" {
  description = "Deployment configuration summary"
  value = {
    policy              = var.deployment_policy
    batch_size          = "${var.batch_size}${var.batch_size_type == "Percentage" ? "%" : " instances"}"
    rolling_updates     = var.rolling_update_enabled
    health_check_path   = var.health_check_path
    enhanced_health     = var.enhanced_health_reporting
  }
}

#--------------------------------------------------------------
# Connection Information (for debugging)
#--------------------------------------------------------------

output "connection_info" {
  description = "Information needed to connect to the environment"
  value = {
    environment_url   = "http://${aws_elastic_beanstalk_environment.env.cname}"
    health_check_url  = "http://${aws_elastic_beanstalk_environment.env.cname}${var.health_check_path}"
    eb_console_url    = "https://${var.aws_region}.console.aws.amazon.com/elasticbeanstalk/home?region=${var.aws_region}#/environment/dashboard?environmentId=${aws_elastic_beanstalk_environment.env.id}"
  }
}
