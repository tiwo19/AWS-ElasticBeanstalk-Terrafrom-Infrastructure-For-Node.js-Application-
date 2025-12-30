terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.0"
    }
  }
  backend "s3" {
    bucket       = "my-terraform-state-bucket-clientvaulthq"
    key          = "envs/dev/terraform.tfstate"
    region       = "us-east-1"
    encrypt      = true
    use_lockfile = true
  }
}

provider "aws" {
  region = local.aws_region
}

#--------------------------------------------------------------
# Local Variables - Centralized Configuration
#--------------------------------------------------------------
locals {
  environment  = "dev"
  aws_region   = "us-east-1"
  project_name = "clientvault"

  common_tags = {
    Project     = "ClientVault"
    Environment = local.environment
    ManagedBy   = "Terraform"
  }
}

# Get current AWS account ID dynamically
data "aws_caller_identity" "current" {}

#--------------------------------------------------------------
# VPC Module - Network Infrastructure
#--------------------------------------------------------------
module "vpc" {
  source = "../../modules/vpc"

  environment = local.environment

  # VPC Configuration
  vpc_cidr = "10.0.0.0/16"
  az_count = 2

  # NAT Gateway - Single for dev (cost savings)
  enable_nat_gateway = true
  single_nat_gateway = true  # Use one NAT for all AZs in dev

  # Application port (Node.js)
  app_port = 8080

  # SSH access - enable for debugging if needed
  enable_ssh_access = true
  ssh_cidr_blocks   = []

  # Flow logs - disable for dev (cost savings)
  enable_flow_logs = false

  tags = local.common_tags
}

#--------------------------------------------------------------
# S3 Module - Frontend & Documents Storage
#--------------------------------------------------------------
module "s3" {
  source = "../../modules/s3-frontend"

  environment  = local.environment
  project_name = local.project_name

  # CORS - allow all for dev (restrict in prod)
  allowed_origins = ["*"]

  # Lifecycle settings
  frontend_version_retention_days  = 30  # Shorter for dev
  documents_version_retention_days = 90  # Shorter for dev

  # CloudFront - leave empty until CloudFront module is ready
  cloudfront_distribution_arn = ""

  # Documents bucket - grant access to EB role
  documents_access_role_arns = [module.iam.eb_ec2_role_arn]

  # Encryption - use default AWS managed keys for dev
  documents_kms_key_arn = ""

  tags = local.common_tags
}

#--------------------------------------------------------------
# IAM Module - Roles and Policies for Elastic Beanstalk
#--------------------------------------------------------------
module "iam" {
  source = "../../modules/iam"

  # Required variables
  environment    = local.environment
  aws_region     = local.aws_region
  aws_account_id = data.aws_caller_identity.current.account_id

  # S3 buckets the app needs access to
  s3_bucket_arns = module.s3.all_bucket_arns

  # CloudWatch log groups (scoped to environment)
  cloudwatch_log_group_arns = []

  # RDS IAM auth - enable after RDS is created
  # Set to true and provide rds_resource_id after first apply
  enable_rds_iam_auth = false
  rds_resource_id     = ""  # Will be: module.rds.db_instance_resource_id

  # SSM Parameter Store path for secrets
  ssm_parameter_path_prefix = "/${local.environment}"

  # Feature flags
  create_eb_worker_role             = true
  create_multicontainer_docker_role = false

  tags = local.common_tags
}

#--------------------------------------------------------------
# RDS Module - PostgreSQL Database
#--------------------------------------------------------------
module "rds" {
  source = "../../modules/rds-postgres"

  environment  = local.environment
  project_name = local.project_name

  # Use VPC module's subnet group and security group
  db_subnet_group_name = module.vpc.db_subnet_group_name
  security_group_ids   = [module.vpc.database_security_group_id]

  # Database Configuration
  engine_version  = "16.6"
  instance_class  = "db.t3.medium"  # Dev sizing
  database_name   = "clientvault"
  master_username = "dbadmin"

  # Storage
  allocated_storage     = 100
  max_allocated_storage = 200  # Autoscale limit for dev
  storage_type          = "gp3"

  # High Availability - disabled for dev (cost savings)
  multi_az = false

  # Backups
  backup_retention_period = 7
  backup_window           = "03:00-04:00"
  maintenance_window      = "sun:04:00-sun:05:00"

  # Monitoring
  performance_insights_enabled = true
  enhanced_monitoring_interval = 60
  create_cloudwatch_alarms     = false  # Enable in prod

  # Security
  iam_database_authentication_enabled = false  # Enable if using IAM auth
  deletion_protection                 = false  # Allow deletion in dev
  apply_immediately                   = true   # Apply changes immediately in dev

  tags = local.common_tags
}

#--------------------------------------------------------------
# Elastic Beanstalk Module - Node.js Backend
#--------------------------------------------------------------
module "eb" {
  source = "../../modules/eb-environment"

  environment  = local.environment
  project_name = local.project_name
  aws_region   = local.aws_region

  # VPC Configuration
  vpc_id             = module.vpc.vpc_id
  private_subnet_ids = module.vpc.private_subnet_ids
  public_subnet_ids  = module.vpc.public_subnet_ids

  # Security Groups
  app_security_group_id = module.vpc.application_security_group_id
  alb_security_group_id = module.vpc.alb_security_group_id

  # IAM Configuration
  instance_profile_name = module.iam.eb_instance_profile_name
  eb_service_role_arn   = module.iam.eb_service_role_arn

  # Instance Configuration - Dev sizing
  instance_type = "t3.medium"
  min_instances = 1
  max_instances = 2  # Allow scaling to 2 for dev testing

  # Load Balancer - HTTP only for dev (add HTTPS in staging/prod)
  enable_https = false

  # Session stickiness for session-based auth
  stickiness_enabled  = true
  stickiness_duration = 86400  # 24 hours

  # Health Check
  health_check_path = "/api/health"

  # Database Configuration
  database_host     = module.rds.db_address
  database_port     = module.rds.db_port
  database_name     = module.rds.db_name
  database_username = module.rds.db_username

  # S3 Configuration
  s3_documents_bucket = module.s3.documents_bucket_name
  s3_frontend_bucket  = module.s3.frontend_bucket_name

  # Environment Variables
  environment_variables = {
    # Session secret - CHANGE THIS! Use a strong random value
    SESSION_SECRET = "CHANGE-ME-use-a-strong-random-value"

    # Placeholders for third-party API keys
    # Set real values via AWS Console or use SSM for secrets
    OPENAI_API_KEY        = "placeholder-set-via-console"
    STRIPE_SECRET_KEY     = "placeholder-set-via-console"
    STRIPE_WEBHOOK_SECRET = "placeholder-set-via-console"
  }

  # SSM Paths - Application reads secrets from SSM at runtime
  ssm_parameter_paths = {
    DATABASE_PASSWORD_SSM_PATH = module.rds.ssm_parameter_password_path
  }

  # Deployment Configuration (Rolling per ADR-003)
  deployment_policy = "Rolling"
  batch_size_type   = "Percentage"
  batch_size        = 50

  # Logging
  stream_logs              = true
  log_retention_days       = 30
  health_streaming_enabled = true

  # Managed Updates - Weekly on Sunday at 3 AM
  managed_actions_enabled    = true
  managed_actions_start_time = "Sun:03:00"

  # Node.js Configuration
  node_command = "npm start"

  tags = local.common_tags
}

#--------------------------------------------------------------
# CloudFront Module - CDN for Frontend (Optional)
#--------------------------------------------------------------
# Uncomment when ready to add CloudFront distribution
#
# module "cloudfront" {
#   source = "../../modules/cloudfront"
#
#   environment  = local.environment
#   project_name = local.project_name
#
#   # S3 Origin - Frontend Bucket
#   s3_bucket_name                 = module.s3.frontend_bucket_name
#   s3_bucket_regional_domain_name = module.s3.frontend_bucket_regional_domain_name
#   s3_bucket_arn                  = module.s3.frontend_bucket_arn
#
#   # No custom domain for dev (use CloudFront domain)
#   domain_name         = ""
#   acm_certificate_arn = ""
#
#   # Cost-effective for dev
#   price_class = "PriceClass_100"  # North America & Europe only
#
#   # Security headers
#   create_security_headers_policy = true
#   cors_allowed_origins           = ["*"]
#
#   tags = local.common_tags
# }
#
# # Apply CloudFront bucket policy to S3
# resource "aws_s3_bucket_policy" "frontend_cloudfront" {
#   bucket = module.s3.frontend_bucket_id
#   policy = module.cloudfront.s3_bucket_policy_json
# }

#==============================================================
# OUTPUTS - Values needed for Elastic Beanstalk and other modules
#==============================================================

#--------------------------------------------------------------
# VPC Outputs
#--------------------------------------------------------------
output "vpc_id" {
  description = "VPC ID for Elastic Beanstalk and other resources"
  value       = module.vpc.vpc_id
}

output "public_subnet_ids" {
  description = "Public subnet IDs for ALB"
  value       = module.vpc.public_subnet_ids
}

output "private_subnet_ids" {
  description = "Private subnet IDs for EB EC2 instances"
  value       = module.vpc.private_subnet_ids
}

output "alb_security_group_id" {
  description = "Security group ID for Application Load Balancer"
  value       = module.vpc.alb_security_group_id
}

output "app_security_group_id" {
  description = "Security group ID for application instances"
  value       = module.vpc.application_security_group_id
}

#--------------------------------------------------------------
# IAM Outputs - For Elastic Beanstalk Configuration
#--------------------------------------------------------------
output "eb_instance_profile_name" {
  description = "Instance profile name for Elastic Beanstalk EC2 instances"
  value       = module.iam.eb_instance_profile_name
}

output "eb_service_role_arn" {
  description = "Service role ARN for Elastic Beanstalk"
  value       = module.iam.eb_service_role_arn
}

#--------------------------------------------------------------
# S3 Outputs
#--------------------------------------------------------------
output "frontend_bucket_name" {
  description = "S3 bucket name for React frontend assets"
  value       = module.s3.frontend_bucket_name
}

output "documents_bucket_name" {
  description = "S3 bucket name for document storage"
  value       = module.s3.documents_bucket_name
}

output "frontend_website_endpoint" {
  description = "S3 website endpoint (for CloudFront origin)"
  value       = module.s3.frontend_website_endpoint
}

#--------------------------------------------------------------
# RDS Outputs - For Application Configuration
#--------------------------------------------------------------
output "db_endpoint" {
  description = "RDS endpoint (host:port)"
  value       = module.rds.db_endpoint
}

output "db_address" {
  description = "RDS hostname"
  value       = module.rds.db_address
}

output "db_port" {
  description = "RDS port"
  value       = module.rds.db_port
}

output "db_name" {
  description = "Database name"
  value       = module.rds.db_name
}

output "db_instance_resource_id" {
  description = "RDS resource ID (for IAM authentication)"
  value       = module.rds.db_instance_resource_id
}

#--------------------------------------------------------------
# SSM Parameter Paths - For Application to Read Secrets
#--------------------------------------------------------------
output "ssm_db_password_path" {
  description = "SSM path for database password"
  value       = module.rds.ssm_parameter_password_path
}

output "ssm_db_connection_string_path" {
  description = "SSM path for full database connection string"
  value       = module.rds.ssm_parameter_connection_string_path
}

#--------------------------------------------------------------
# Elastic Beanstalk Outputs
#--------------------------------------------------------------
output "eb_environment_url" {
  description = "Elastic Beanstalk environment URL"
  value       = module.eb.load_balancer_url
}

output "eb_environment_cname" {
  description = "Elastic Beanstalk environment CNAME"
  value       = module.eb.environment_cname
}

output "eb_application_name" {
  description = "Elastic Beanstalk application name"
  value       = module.eb.application_name
}

output "eb_environment_name" {
  description = "Elastic Beanstalk environment name"
  value       = module.eb.environment_name
}

output "eb_health_check_url" {
  description = "Health check endpoint URL"
  value       = module.eb.connection_info.health_check_url
}

#--------------------------------------------------------------
# Summary Output - All EB-Required Values
#--------------------------------------------------------------
output "elastic_beanstalk_config" {
  description = "All values needed for Elastic Beanstalk environment configuration"
  value = {
    # VPC Configuration
    vpc_id             = module.vpc.vpc_id
    public_subnets     = join(",", module.vpc.public_subnet_ids)
    private_subnets    = join(",", module.vpc.private_subnet_ids)
    alb_security_group = module.vpc.alb_security_group_id
    app_security_group = module.vpc.application_security_group_id

    # IAM Configuration
    instance_profile = module.iam.eb_instance_profile_name
    service_role     = module.iam.eb_service_role_arn

    # Database Configuration (for EB environment variables)
    database = {
      host              = module.rds.db_address
      port              = module.rds.db_port
      name              = module.rds.db_name
      username          = module.rds.db_username
      ssm_password_path = module.rds.ssm_parameter_password_path
    }

    # S3 Configuration
    s3 = {
      frontend_bucket  = module.s3.frontend_bucket_name
      documents_bucket = module.s3.documents_bucket_name
    }

    # Elastic Beanstalk
    eb = {
      application_name  = module.eb.application_name
      environment_name  = module.eb.environment_name
      environment_url   = module.eb.load_balancer_url
      environment_cname = module.eb.environment_cname
      health_check_url  = module.eb.connection_info.health_check_url
    }
  }
  sensitive = true
}