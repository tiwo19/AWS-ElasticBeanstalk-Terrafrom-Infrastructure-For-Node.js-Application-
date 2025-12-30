#--------------------------------------------------------------
# IAM Module - Roles and Policies
#--------------------------------------------------------------
# This module creates IAM roles and policies for Elastic Beanstalk
# deployments following AWS security best practices and least-privilege.
#--------------------------------------------------------------

locals {
  # Common tags for all resources
  common_tags = merge(var.tags, {
    Module      = "iam"
    Environment = var.environment
    ManagedBy   = "terraform"
  })

  # Build S3 resource ARNs (bucket + objects)
  s3_resources = length(var.s3_bucket_arns) > 0 ? flatten([
    for arn in var.s3_bucket_arns : [arn, "${arn}/*"]
  ]) : []

  # Build CloudWatch Log Group ARNs
  cloudwatch_resources = length(var.cloudwatch_log_group_arns) > 0 ? [
    for arn in var.cloudwatch_log_group_arns : "${arn}:*"
  ] : ["arn:aws:logs:${var.aws_region}:${var.aws_account_id}:log-group:/${var.environment}/*:*"]

  # SSM path - use provided or default to environment-based path
  ssm_parameter_path = var.ssm_parameter_path_prefix != "" ? var.ssm_parameter_path_prefix : "/${var.environment}"
}

#--------------------------------------------------------------
# Elastic Beanstalk EC2 Instance Role
#--------------------------------------------------------------
resource "aws_iam_role" "eb_ec2_role" {
  name = "${var.environment}-eb-ec2-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "ec2.amazonaws.com"
        }
      }                
    ]
  })

  tags = merge(local.common_tags, {
    Name = "${var.environment}-eb-ec2-role"
  })
}

# Instance Profile for EC2 instances in Elastic Beanstalk
resource "aws_iam_instance_profile" "eb_instance_profile" {
  name = "${var.environment}-eb-instance-profile"
  role = aws_iam_role.eb_ec2_role.name

  tags = local.common_tags
}

#--------------------------------------------------------------
# Elastic Beanstalk Service Role
#--------------------------------------------------------------
resource "aws_iam_role" "eb_service_role" {
  name = "${var.environment}-eb-service-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "elasticbeanstalk.amazonaws.com"
        }
      }
    ]
  })

  tags = merge(local.common_tags, {
    Name = "${var.environment}-eb-service-role"
  })
}

#--------------------------------------------------------------
# AWS Managed Policy Attachments - EB Service Role
#--------------------------------------------------------------
resource "aws_iam_role_policy_attachment" "eb_service_health" {
  role       = aws_iam_role.eb_service_role.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSElasticBeanstalkEnhancedHealth"
}

resource "aws_iam_role_policy_attachment" "eb_service_managed_updates" {
  role       = aws_iam_role.eb_service_role.name
  policy_arn = "arn:aws:iam::aws:policy/AWSElasticBeanstalkManagedUpdatesCustomerRolePolicy"
}

#--------------------------------------------------------------
# AWS Managed Policy Attachments - EC2 Role
#--------------------------------------------------------------
resource "aws_iam_role_policy_attachment" "eb_web_tier" {
  role       = aws_iam_role.eb_ec2_role.name
  policy_arn = "arn:aws:iam::aws:policy/AWSElasticBeanstalkWebTier"
}

resource "aws_iam_role_policy_attachment" "eb_worker_tier" {
  count = var.create_eb_worker_role ? 1 : 0

  role       = aws_iam_role.eb_ec2_role.name
  policy_arn = "arn:aws:iam::aws:policy/AWSElasticBeanstalkWorkerTier"
}

resource "aws_iam_role_policy_attachment" "eb_multicontainer_docker" {
  count = var.create_multicontainer_docker_role ? 1 : 0

  role       = aws_iam_role.eb_ec2_role.name
  policy_arn = "arn:aws:iam::aws:policy/AWSElasticBeanstalkMulticontainerDocker"
}

#--------------------------------------------------------------
# S3 Access Policy - Least Privilege
#--------------------------------------------------------------
resource "aws_iam_policy" "s3_access" {
  count = length(var.s3_bucket_arns) > 0 ? 1 : 0

  name        = "${var.environment}-s3-access-policy"
  description = "Policy for accessing specific S3 buckets from EC2 instances"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "S3BucketAccess"
        Effect = "Allow"
        Action = [
          "s3:GetObject",
          "s3:PutObject",
          "s3:DeleteObject",
          "s3:ListBucket",
          "s3:GetObjectVersion",
          "s3:GetObjectTagging",
          "s3:PutObjectTagging"
        ]
        Resource = local.s3_resources
      }
    ]
  })

  tags = local.common_tags
}

resource "aws_iam_role_policy_attachment" "s3_access" {
  count = length(var.s3_bucket_arns) > 0 ? 1 : 0

  role       = aws_iam_role.eb_ec2_role.name
  policy_arn = aws_iam_policy.s3_access[0].arn
}

#--------------------------------------------------------------
# RDS Access Policy - IAM Authentication
#--------------------------------------------------------------
resource "aws_iam_policy" "rds_access" {
  count = var.enable_rds_iam_auth ? 1 : 0

  name        = "${var.environment}-rds-access-policy"
  description = "Policy for IAM authentication to RDS"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "RDSDescribe"
        Effect = "Allow"
        Action = [
          "rds:DescribeDBInstances",
          "rds:DescribeDBClusters"
        ]
        Resource = [
          "arn:aws:rds:${var.aws_region}:${var.aws_account_id}:db:${var.environment}-*",
          "arn:aws:rds:${var.aws_region}:${var.aws_account_id}:cluster:${var.environment}-*"
        ]
      },
      {
        Sid    = "RDSIAMConnect"
        Effect = "Allow"
        Action = [
          "rds-db:connect"
        ]
        Resource = var.rds_resource_id != "" ? [
          "arn:aws:rds-db:${var.aws_region}:${var.aws_account_id}:dbuser:${var.rds_resource_id}/*"
        ] : []
      }
    ]
  })

  tags = local.common_tags
}

resource "aws_iam_role_policy_attachment" "rds_access" {
  count = var.enable_rds_iam_auth ? 1 : 0

  role       = aws_iam_role.eb_ec2_role.name
  policy_arn = aws_iam_policy.rds_access[0].arn
}

#--------------------------------------------------------------
# CloudWatch Logs Policy - Scoped to Environment
#--------------------------------------------------------------
resource "aws_iam_policy" "cloudwatch_logs" {
  name        = "${var.environment}-cloudwatch-logs-policy"
  description = "Policy for writing logs to CloudWatch"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "CloudWatchLogsAccess"
        Effect = "Allow"
        Action = [
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:PutLogEvents",
          "logs:DescribeLogStreams",
          "logs:DescribeLogGroups"
        ]
        Resource = local.cloudwatch_resources
      }
    ]
  })

  tags = local.common_tags
}

resource "aws_iam_role_policy_attachment" "cloudwatch_logs" {
  role       = aws_iam_role.eb_ec2_role.name
  policy_arn = aws_iam_policy.cloudwatch_logs.arn
}

#--------------------------------------------------------------
# SSM Parameter Store Access Policy
#--------------------------------------------------------------
resource "aws_iam_policy" "ssm_policy" {
  name        = "${var.environment}-eb-ssm-policy"
  description = "Policy for reading secrets from SSM Parameter Store"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "SSMParameterAccess"
        Effect = "Allow"
        Action = [
          "ssm:GetParameter",
          "ssm:GetParameters",
          "ssm:GetParametersByPath"
        ]
        Resource = [
          "arn:aws:ssm:${var.aws_region}:${var.aws_account_id}:parameter${local.ssm_parameter_path}/*"
        ]
      },
      {
        Sid    = "SSMDescribe"
        Effect = "Allow"
        Action = [
          "ssm:DescribeParameters"
        ]
        Resource = "*"
        Condition = {
          StringEquals = {
            "ssm:ResourceTag/Environment" = var.environment
          }
        }
      }
    ]
  })

  tags = local.common_tags
}

resource "aws_iam_role_policy_attachment" "ssm_policy_attachment" {
  role       = aws_iam_role.eb_ec2_role.name
  policy_arn = aws_iam_policy.ssm_policy.arn
}