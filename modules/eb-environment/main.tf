#--------------------------------------------------------------
# Elastic Beanstalk Module
#--------------------------------------------------------------
# This module creates an Elastic Beanstalk Application and Environment
# for deploying the Node.js backend application.
#
# Architecture:
# - Load-balanced environment with configurable instance count
# - Deployed in private subnets with ALB in public subnets
# - Rolling deployment strategy for zero-downtime updates
# - Environment variables for application configuration
#--------------------------------------------------------------

locals {
  common_tags = merge(var.tags, {
    Module      = "eb-environment"
    Environment = var.environment
    ManagedBy   = "terraform"
  })

  # Application and environment naming
  app_name = "${var.project_name}-app"
  env_name = "${var.project_name}-${var.environment}"

  # Solution stack - Node.js 20 on Amazon Linux 2023
  solution_stack_name = var.solution_stack_name != "" ? var.solution_stack_name : "64bit Amazon Linux 2023 v6.7.1 running Node.js 20"

  # Combine user-provided env vars with required ones
  default_env_vars = {
    NODE_ENV                = var.node_env
    AWS_REGION              = var.aws_region
    AWS_S3_BUCKET           = var.s3_documents_bucket
    AWS_S3_FRONTEND_BUCKET  = var.s3_frontend_bucket
    PORT                    = tostring(var.app_port)
  }

  # Database environment variables (if provided)
  database_env_vars = var.database_host != "" ? {
    DATABASE_HOST     = var.database_host
    DATABASE_PORT     = tostring(var.database_port)
    DATABASE_NAME     = var.database_name
    DATABASE_USERNAME = var.database_username
    # DATABASE_URL is set separately if connection string is provided
  } : {}

  # Merge all environment variables
  all_env_vars = merge(
    local.default_env_vars,
    local.database_env_vars,
    var.environment_variables
  )
}

#--------------------------------------------------------------
# Elastic Beanstalk Application
#--------------------------------------------------------------
resource "aws_elastic_beanstalk_application" "app" {
  name        = local.app_name
  description = "${var.project_name} application managed by Terraform"

  appversion_lifecycle {
    service_role          = var.eb_service_role_arn
    max_count             = var.app_version_max_count
    delete_source_from_s3 = true
  }

  tags = merge(local.common_tags, {
    Name = local.app_name
  })
}

#--------------------------------------------------------------
# Elastic Beanstalk Environment
#--------------------------------------------------------------
resource "aws_elastic_beanstalk_environment" "env" {
  name                = local.env_name
  application         = aws_elastic_beanstalk_application.app.name
  solution_stack_name = local.solution_stack_name
  tier                = "WebServer"

  # Wait for environment to be ready
  wait_for_ready_timeout = var.wait_for_ready_timeout

  #------------------------------------------------------------
  # VPC Configuration
  #------------------------------------------------------------
  setting {
    namespace = "aws:ec2:vpc"
    name      = "VPCId"
    value     = var.vpc_id
  }

  setting {
    namespace = "aws:ec2:vpc"
    name      = "Subnets"
    value     = join(",", var.private_subnet_ids)
  }

  setting {
    namespace = "aws:ec2:vpc"
    name      = "ELBSubnets"
    value     = join(",", var.public_subnet_ids)
  }

  setting {
    namespace = "aws:ec2:vpc"
    name      = "ELBScheme"
    value     = var.elb_scheme
  }

  setting {
    namespace = "aws:ec2:vpc"
    name      = "AssociatePublicIpAddress"
    value     = "false"  # Instances in private subnets
  }

  #------------------------------------------------------------
  # Instance Configuration
  #------------------------------------------------------------
  setting {
    namespace = "aws:autoscaling:launchconfiguration"
    name      = "InstanceType"
    value     = var.instance_type
  }

  setting {
    namespace = "aws:autoscaling:launchconfiguration"
    name      = "IamInstanceProfile"
    value     = var.instance_profile_name
  }

  setting {
    namespace = "aws:autoscaling:launchconfiguration"
    name      = "SecurityGroups"
    value     = var.app_security_group_id
  }

  setting {
    namespace = "aws:autoscaling:launchconfiguration"
    name      = "RootVolumeType"
    value     = var.root_volume_type
  }

  setting {
    namespace = "aws:autoscaling:launchconfiguration"
    name      = "RootVolumeSize"
    value     = tostring(var.root_volume_size)
  }

  #------------------------------------------------------------
  # Auto Scaling Configuration
  #------------------------------------------------------------
  setting {
    namespace = "aws:autoscaling:asg"
    name      = "MinSize"
    value     = tostring(var.min_instances)
  }

  setting {
    namespace = "aws:autoscaling:asg"
    name      = "MaxSize"
    value     = tostring(var.max_instances)
  }

  setting {
    namespace = "aws:autoscaling:trigger"
    name      = "MeasureName"
    value     = "CPUUtilization"
  }

  setting {
    namespace = "aws:autoscaling:trigger"
    name      = "Unit"
    value     = "Percent"
  }

  setting {
    namespace = "aws:autoscaling:trigger"
    name      = "UpperThreshold"
    value     = tostring(var.autoscale_upper_threshold)
  }

  setting {
    namespace = "aws:autoscaling:trigger"
    name      = "LowerThreshold"
    value     = tostring(var.autoscale_lower_threshold)
  }

  #------------------------------------------------------------
  # Load Balancer Configuration
  #------------------------------------------------------------
  setting {
    namespace = "aws:elasticbeanstalk:environment"
    name      = "EnvironmentType"
    value     = "LoadBalanced"
  }

  setting {
    namespace = "aws:elasticbeanstalk:environment"
    name      = "LoadBalancerType"
    value     = "application"
  }

  setting {
    namespace = "aws:elasticbeanstalk:environment"
    name      = "ServiceRole"
    value     = var.eb_service_role_arn
  }

  # ALB Security Group
  setting {
    namespace = "aws:elbv2:loadbalancer"
    name      = "SecurityGroups"
    value     = var.alb_security_group_id
  }

  setting {
    namespace = "aws:elbv2:loadbalancer"
    name      = "ManagedSecurityGroup"
    value     = var.alb_security_group_id
  }

  # Default listener (HTTP on port 80)
  setting {
    namespace = "aws:elbv2:listener:default"
    name      = "ListenerEnabled"
    value     = var.enable_https ? "false" : "true"
  }

  # HTTPS Listener (port 443) - only if certificate is provided
  dynamic "setting" {
    for_each = var.enable_https ? [1] : []
    content {
      namespace = "aws:elbv2:listener:443"
      name      = "ListenerEnabled"
      value     = "true"
    }
  }

  dynamic "setting" {
    for_each = var.enable_https ? [1] : []
    content {
      namespace = "aws:elbv2:listener:443"
      name      = "Protocol"
      value     = "HTTPS"
    }
  }

  dynamic "setting" {
    for_each = var.enable_https ? [1] : []
    content {
      namespace = "aws:elbv2:listener:443"
      name      = "SSLCertificateArns"
      value     = var.ssl_certificate_arn
    }
  }

  dynamic "setting" {
    for_each = var.enable_https ? [1] : []
    content {
      namespace = "aws:elbv2:listener:443"
      name      = "SSLPolicy"
      value     = var.ssl_policy
    }
  }

  # HTTP to HTTPS redirect (if HTTPS enabled)
  dynamic "setting" {
    for_each = var.enable_https && var.redirect_http_to_https ? [1] : []
    content {
      namespace = "aws:elbv2:listener:80"
      name      = "ListenerEnabled"
      value     = "true"
    }
  }

  dynamic "setting" {
    for_each = var.enable_https && var.redirect_http_to_https ? [1] : []
    content {
      namespace = "aws:elbv2:listener:80"
      name      = "Protocol"
      value     = "HTTP"
    }
  }

  dynamic "setting" {
    for_each = var.enable_https && var.redirect_http_to_https ? [1] : []
    content {
      namespace = "aws:elbv2:listener:80"
      name      = "Rules"
      value     = "default"
    }
  }

  # Target Group Health Check
  setting {
    namespace = "aws:elasticbeanstalk:environment:process:default"
    name      = "HealthCheckPath"
    value     = var.health_check_path
  }

  setting {
    namespace = "aws:elasticbeanstalk:environment:process:default"
    name      = "MatcherHTTPCode"
    value     = var.health_check_matcher
  }

  setting {
    namespace = "aws:elasticbeanstalk:environment:process:default"
    name      = "HealthCheckInterval"
    value     = tostring(var.health_check_interval)
  }

  setting {
    namespace = "aws:elasticbeanstalk:environment:process:default"
    name      = "HealthCheckTimeout"
    value     = tostring(var.health_check_timeout)
  }

  setting {
    namespace = "aws:elasticbeanstalk:environment:process:default"
    name      = "HealthyThresholdCount"
    value     = tostring(var.healthy_threshold)
  }

  setting {
    namespace = "aws:elasticbeanstalk:environment:process:default"
    name      = "UnhealthyThresholdCount"
    value     = tostring(var.unhealthy_threshold)
  }

  setting {
    namespace = "aws:elasticbeanstalk:environment:process:default"
    name      = "Port"
    value     = tostring(var.app_port)
  }

  setting {
    namespace = "aws:elasticbeanstalk:environment:process:default"
    name      = "Protocol"
    value     = "HTTP"
  }

  setting {
    namespace = "aws:elasticbeanstalk:environment:process:default"
    name      = "StickinessEnabled"
    value     = var.stickiness_enabled ? "true" : "false"
  }

  setting {
    namespace = "aws:elasticbeanstalk:environment:process:default"
    name      = "StickinessLBCookieDuration"
    value     = tostring(var.stickiness_duration)
  }

  #------------------------------------------------------------
  # Deployment Configuration (Rolling - per ADR-003)
  #------------------------------------------------------------
  setting {
    namespace = "aws:elasticbeanstalk:command"
    name      = "DeploymentPolicy"
    value     = var.deployment_policy
  }

  setting {
    namespace = "aws:elasticbeanstalk:command"
    name      = "BatchSizeType"
    value     = var.batch_size_type
  }

  setting {
    namespace = "aws:elasticbeanstalk:command"
    name      = "BatchSize"
    value     = tostring(var.batch_size)
  }

  setting {
    namespace = "aws:elasticbeanstalk:command"
    name      = "Timeout"
    value     = tostring(var.deployment_timeout)
  }

  setting {
    namespace = "aws:elasticbeanstalk:command"
    name      = "IgnoreHealthCheck"
    value     = var.ignore_health_check_during_deployment ? "true" : "false"
  }

  #------------------------------------------------------------
  # Rolling Updates Configuration
  #------------------------------------------------------------
  setting {
    namespace = "aws:autoscaling:updatepolicy:rollingupdate"
    name      = "RollingUpdateEnabled"
    value     = var.rolling_update_enabled ? "true" : "false"
  }

  setting {
    namespace = "aws:autoscaling:updatepolicy:rollingupdate"
    name      = "RollingUpdateType"
    value     = var.rolling_update_type
  }

  #------------------------------------------------------------
  # Health Reporting
  #------------------------------------------------------------
  setting {
    namespace = "aws:elasticbeanstalk:healthreporting:system"
    name      = "SystemType"
    value     = var.enhanced_health_reporting ? "enhanced" : "basic"
  }

  setting {
    namespace = "aws:elasticbeanstalk:healthreporting:system"
    name      = "HealthCheckSuccessThreshold"
    value     = var.health_check_success_threshold
  }

  #------------------------------------------------------------
  # CloudWatch Logs
  #------------------------------------------------------------
  setting {
    namespace = "aws:elasticbeanstalk:cloudwatch:logs"
    name      = "StreamLogs"
    value     = var.stream_logs ? "true" : "false"
  }

  setting {
    namespace = "aws:elasticbeanstalk:cloudwatch:logs"
    name      = "DeleteOnTerminate"
    value     = var.delete_logs_on_terminate ? "true" : "false"
  }

  setting {
    namespace = "aws:elasticbeanstalk:cloudwatch:logs"
    name      = "RetentionInDays"
    value     = tostring(var.log_retention_days)
  }

  setting {
    namespace = "aws:elasticbeanstalk:cloudwatch:logs:health"
    name      = "HealthStreamingEnabled"
    value     = var.health_streaming_enabled ? "true" : "false"
  }

  setting {
    namespace = "aws:elasticbeanstalk:cloudwatch:logs:health"
    name      = "DeleteOnTerminate"
    value     = var.delete_logs_on_terminate ? "true" : "false"
  }

  setting {
    namespace = "aws:elasticbeanstalk:cloudwatch:logs:health"
    name      = "RetentionInDays"
    value     = tostring(var.log_retention_days)
  }

  #------------------------------------------------------------
  # Managed Updates (Platform Updates)
  #------------------------------------------------------------
  setting {
    namespace = "aws:elasticbeanstalk:managedactions"
    name      = "ManagedActionsEnabled"
    value     = var.managed_actions_enabled ? "true" : "false"
  }

  dynamic "setting" {
    for_each = var.managed_actions_enabled ? [1] : []
    content {
      namespace = "aws:elasticbeanstalk:managedactions"
      name      = "PreferredStartTime"
      value     = var.managed_actions_start_time
    }
  }

  dynamic "setting" {
    for_each = var.managed_actions_enabled ? [1] : []
    content {
      namespace = "aws:elasticbeanstalk:managedactions:platformupdate"
      name      = "UpdateLevel"
      value     = var.platform_update_level
    }
  }

  #------------------------------------------------------------
  # Environment Variables
  #------------------------------------------------------------
  # Required environment variables
  dynamic "setting" {
    for_each = local.all_env_vars
    content {
      namespace = "aws:elasticbeanstalk:application:environment"
      name      = setting.key
      value     = setting.value
    }
  }

  # DATABASE_URL (if connection string provided)
  dynamic "setting" {
    for_each = var.database_url != "" ? [1] : []
    content {
      namespace = "aws:elasticbeanstalk:application:environment"
      name      = "DATABASE_URL"
      value     = var.database_url
    }
  }

  # SSM-based secrets (application will read from SSM at runtime)
  dynamic "setting" {
    for_each = var.ssm_parameter_paths
    content {
      namespace = "aws:elasticbeanstalk:application:environment"
      name      = setting.key
      value     = setting.value
    }
  }

  tags = merge(local.common_tags, {
    Name = local.env_name
  })

  lifecycle {
    ignore_changes = [
      # Ignore changes made outside Terraform (e.g., EB console deployments)
      setting,
    ]
  }
}

#--------------------------------------------------------------
# Application Version (Optional - for initial deployment)
#--------------------------------------------------------------
resource "aws_s3_bucket" "app_versions" {
  count = var.create_app_version_bucket ? 1 : 0

  bucket = "${var.project_name}-${var.environment}-app-versions"

  tags = merge(local.common_tags, {
    Name = "${var.project_name}-${var.environment}-app-versions"
  })
}

resource "aws_s3_bucket_versioning" "app_versions" {
  count = var.create_app_version_bucket ? 1 : 0

  bucket = aws_s3_bucket.app_versions[0].id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "app_versions" {
  count = var.create_app_version_bucket ? 1 : 0

  bucket = aws_s3_bucket.app_versions[0].id

  rule {
    id     = "cleanup-old-versions"
    status = "Enabled"

    # Empty filter applies rule to all objects
    filter {}

    noncurrent_version_expiration {
      noncurrent_days = 30
    }

    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }
}
