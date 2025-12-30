#--------------------------------------------------------------
# Elastic Beanstalk Module - Input Variables
#--------------------------------------------------------------

variable "environment" {
  description = "Environment name (e.g., dev, staging, prod)"
  type        = string
}

variable "project_name" {
  description = "Project name used for naming resources"
  type        = string
  default     = "clientvault"
}

variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
}

variable "tags" {
  description = "Tags to apply to all resources"
  type        = map(string)
  default     = {}
}

#--------------------------------------------------------------
# Application Configuration
#--------------------------------------------------------------

variable "solution_stack_name" {
  description = <<-EOT
    Elastic Beanstalk solution stack name. Leave empty for default Node.js 20.
    Find available stacks: aws elasticbeanstalk list-available-solution-stacks
  EOT
  type        = string
  default     = ""
}

variable "app_version_max_count" {
  description = "Maximum number of application versions to keep"
  type        = number
  default     = 50
}

variable "wait_for_ready_timeout" {
  description = "Timeout for environment to be ready"
  type        = string
  default     = "20m"
}

#--------------------------------------------------------------
# VPC Configuration
#--------------------------------------------------------------

variable "vpc_id" {
  description = "VPC ID where Elastic Beanstalk will be deployed"
  type        = string
}

variable "private_subnet_ids" {
  description = "List of private subnet IDs for EC2 instances"
  type        = list(string)
}

variable "public_subnet_ids" {
  description = "List of public subnet IDs for the ALB"
  type        = list(string)
}

variable "elb_scheme" {
  description = "Load balancer scheme: 'public' or 'internal'"
  type        = string
  default     = "public"
}

#--------------------------------------------------------------
# IAM Configuration
#--------------------------------------------------------------

variable "instance_profile_name" {
  description = "IAM instance profile name for EC2 instances"
  type        = string
}

variable "eb_service_role_arn" {
  description = "IAM service role ARN for Elastic Beanstalk"
  type        = string
}

#--------------------------------------------------------------
# Security Groups
#--------------------------------------------------------------

variable "app_security_group_id" {
  description = "Security group ID for EC2 instances"
  type        = string
}

variable "alb_security_group_id" {
  description = "Security group ID for Application Load Balancer"
  type        = string
}

#--------------------------------------------------------------
# Instance Configuration
#--------------------------------------------------------------

variable "instance_type" {
  description = <<-EOT
    EC2 instance type for Elastic Beanstalk instances.
    Recommended:
    - Dev: t3.medium (2 vCPU, 4 GB)
    - Staging: t3.large (2 vCPU, 8 GB)
    - Prod: t3.xlarge or m5.large
  EOT
  type        = string
  default     = "t3.medium"
}

variable "root_volume_type" {
  description = "Root volume type (gp2, gp3, io1)"
  type        = string
  default     = "gp3"
}

variable "root_volume_size" {
  description = "Root volume size in GB"
  type        = number
  default     = 20
}

#--------------------------------------------------------------
# Auto Scaling Configuration
#--------------------------------------------------------------

variable "min_instances" {
  description = "Minimum number of instances in the Auto Scaling Group"
  type        = number
  default     = 1
}

variable "max_instances" {
  description = "Maximum number of instances in the Auto Scaling Group"
  type        = number
  default     = 4
}

variable "autoscale_upper_threshold" {
  description = "CPU threshold for scaling up"
  type        = number
  default     = 70
}

variable "autoscale_lower_threshold" {
  description = "CPU threshold for scaling down"
  type        = number
  default     = 30
}

#--------------------------------------------------------------
# Load Balancer Configuration
#--------------------------------------------------------------

variable "enable_https" {
  description = "Enable HTTPS listener on port 443"
  type        = bool
  default     = false
}

variable "ssl_certificate_arn" {
  description = "ARN of ACM certificate for HTTPS"
  type        = string
  default     = ""
}

variable "ssl_policy" {
  description = "SSL policy for HTTPS listener"
  type        = string
  default     = "ELBSecurityPolicy-TLS13-1-2-2021-06"
}

variable "redirect_http_to_https" {
  description = "Redirect HTTP to HTTPS"
  type        = bool
  default     = true
}

variable "stickiness_enabled" {
  description = "Enable session stickiness"
  type        = bool
  default     = true
}

variable "stickiness_duration" {
  description = "Stickiness cookie duration in seconds"
  type        = number
  default     = 86400  # 24 hours
}

#--------------------------------------------------------------
# Health Check Configuration
#--------------------------------------------------------------

variable "health_check_path" {
  description = "Health check endpoint path"
  type        = string
  default     = "/api/health"
}

variable "health_check_matcher" {
  description = "HTTP status codes for healthy response"
  type        = string
  default     = "200"
}

variable "health_check_interval" {
  description = "Health check interval in seconds"
  type        = number
  default     = 15
}

variable "health_check_timeout" {
  description = "Health check timeout in seconds"
  type        = number
  default     = 5
}

variable "healthy_threshold" {
  description = "Consecutive health checks for healthy status"
  type        = number
  default     = 3
}

variable "unhealthy_threshold" {
  description = "Consecutive health checks for unhealthy status"
  type        = number
  default     = 5
}

variable "health_check_success_threshold" {
  description = "Health check success threshold: Ok, Warning, Degraded, Severe"
  type        = string
  default     = "Ok"
}

variable "enhanced_health_reporting" {
  description = "Enable enhanced health reporting"
  type        = bool
  default     = true
}

#--------------------------------------------------------------
# Deployment Configuration (Rolling - per ADR-003)
#--------------------------------------------------------------

variable "deployment_policy" {
  description = <<-EOT
    Deployment policy. Options:
    - AllAtOnce: Deploy to all instances simultaneously
    - Rolling: Deploy in batches
    - RollingWithAdditionalBatch: Launch new instances first
    - Immutable: Launch new instances, then swap
    - TrafficSplitting: Canary deployment
  EOT
  type        = string
  default     = "Rolling"  # Per ADR-003
}

variable "batch_size_type" {
  description = "Batch size type: Fixed or Percentage"
  type        = string
  default     = "Percentage"
}

variable "batch_size" {
  description = "Batch size value (percentage or fixed number)"
  type        = number
  default     = 50
}

variable "deployment_timeout" {
  description = "Deployment timeout in seconds"
  type        = number
  default     = 600
}

variable "ignore_health_check_during_deployment" {
  description = "Ignore health check during deployment"
  type        = bool
  default     = false
}

variable "rolling_update_enabled" {
  description = "Enable rolling updates for configuration changes"
  type        = bool
  default     = true
}

variable "rolling_update_type" {
  description = "Rolling update type: Time or Health"
  type        = string
  default     = "Health"
}

#--------------------------------------------------------------
# Logging Configuration
#--------------------------------------------------------------

variable "stream_logs" {
  description = "Stream logs to CloudWatch"
  type        = bool
  default     = true
}

variable "delete_logs_on_terminate" {
  description = "Delete CloudWatch logs when environment is terminated"
  type        = bool
  default     = false
}

variable "log_retention_days" {
  description = "CloudWatch log retention in days"
  type        = number
  default     = 30
}

variable "health_streaming_enabled" {
  description = "Stream health events to CloudWatch"
  type        = bool
  default     = true
}

#--------------------------------------------------------------
# Managed Updates
#--------------------------------------------------------------

variable "managed_actions_enabled" {
  description = "Enable managed platform updates"
  type        = bool
  default     = true
}

variable "managed_actions_start_time" {
  description = "Preferred start time for managed actions (UTC)"
  type        = string
  default     = "Sun:03:00"
}

variable "platform_update_level" {
  description = "Platform update level: minor or patch"
  type        = string
  default     = "minor"
}

#--------------------------------------------------------------
# Node.js Configuration
#--------------------------------------------------------------

variable "node_command" {
  description = "Command to start the Node.js application"
  type        = string
  default     = "npm start"
}

variable "node_env" {
  description = "NODE_ENV environment variable"
  type        = string
  default     = "production"
}

variable "app_port" {
  description = "Port the application listens on"
  type        = number
  default     = 8080
}

#--------------------------------------------------------------
# Database Configuration (Optional)
#--------------------------------------------------------------

variable "database_host" {
  description = "Database hostname"
  type        = string
  default     = ""
}

variable "database_port" {
  description = "Database port"
  type        = number
  default     = 5432
}

variable "database_name" {
  description = "Database name"
  type        = string
  default     = ""
}

variable "database_username" {
  description = "Database username"
  type        = string
  default     = ""
}

variable "database_url" {
  description = "Full database connection URL (overrides individual settings)"
  type        = string
  default     = ""
  sensitive   = true
}

#--------------------------------------------------------------
# S3 Configuration
#--------------------------------------------------------------

variable "s3_documents_bucket" {
  description = "S3 bucket name for documents"
  type        = string
  default     = ""
}

variable "s3_frontend_bucket" {
  description = "S3 bucket name for frontend assets"
  type        = string
  default     = ""
}

#--------------------------------------------------------------
# Additional Environment Variables
#--------------------------------------------------------------

variable "environment_variables" {
  description = <<-EOT
    Additional environment variables to set. Example:
    {
      SESSION_SECRET = "your-secret-here"
      OPENAI_API_KEY = "sk-..."
    }
  EOT
  type        = map(string)
  default     = {}
  sensitive   = true
}

variable "ssm_parameter_paths" {
  description = <<-EOT
    SSM parameter paths for secrets. Application reads these at runtime.
    Example:
    {
      DATABASE_PASSWORD_SSM_PATH = "/dev/database/password"
      SESSION_SECRET_SSM_PATH   = "/dev/app/session_secret"
    }
  EOT
  type        = map(string)
  default     = {}
}

#--------------------------------------------------------------
# App Version Bucket
#--------------------------------------------------------------

variable "create_app_version_bucket" {
  description = "Create an S3 bucket for application versions"
  type        = bool
  default     = false
}
