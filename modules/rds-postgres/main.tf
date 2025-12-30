#--------------------------------------------------------------
# RDS PostgreSQL Module
#--------------------------------------------------------------
# This module creates an Amazon RDS PostgreSQL instance with:
# - Configurable instance class and storage
# - Automated backups and encryption
# - Private subnet deployment (no public access)
# - Security group integration with application tier
#--------------------------------------------------------------

locals {
  common_tags = merge(var.tags, {
    Module      = "rds-postgres"
    Environment = var.environment
    ManagedBy   = "terraform"
  })

  # Database identifier
  db_identifier = "${var.project_name}-${var.environment}-postgres"
}

#--------------------------------------------------------------
# Random Password for Master User
#--------------------------------------------------------------
resource "random_password" "master_password" {
  length           = 32
  special          = true
  override_special = "!#$%&*()-_=+[]{}<>:?"
  
  # Exclude characters that cause issues in connection strings
  # Excluded: @ ' " ` / \ 
}

#--------------------------------------------------------------
# DB Subnet Group (Optional - use existing or create new)
#--------------------------------------------------------------
resource "aws_db_subnet_group" "this" {
  count = var.create_db_subnet_group ? 1 : 0

  name        = "${var.environment}-rds-subnet-group"
  description = "Database subnet group for ${var.environment} RDS instances"
  subnet_ids  = var.database_subnet_ids

  tags = merge(local.common_tags, {
    Name = "${var.environment}-rds-subnet-group"
  })
}

#--------------------------------------------------------------
# Security Group for RDS (Optional - use existing or create new)
#--------------------------------------------------------------
resource "aws_security_group" "rds" {
  count = var.create_security_group ? 1 : 0

  name        = "${var.environment}-rds-sg"
  description = "Security group for RDS PostgreSQL - allows inbound from application tier only"
  vpc_id      = var.vpc_id

  # PostgreSQL from application security group only
  ingress {
    description     = "PostgreSQL from application tier"
    from_port       = 5432
    to_port         = 5432
    protocol        = "tcp"
    security_groups = var.application_security_group_ids
  }

  # Outbound - typically not needed for RDS but required for internal AWS operations
  egress {
    description = "All outbound traffic"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(local.common_tags, {
    Name = "${var.environment}-rds-sg"
  })

  lifecycle {
    create_before_destroy = true
  }
}

#--------------------------------------------------------------
# RDS Parameter Group (PostgreSQL Tuning)
#--------------------------------------------------------------
resource "aws_db_parameter_group" "postgres" {
  name        = "${var.environment}-postgres${replace(var.engine_version, ".", "")}-params"
  family      = "postgres${split(".", var.engine_version)[0]}"
  description = "Custom parameter group for ${var.environment} PostgreSQL ${var.engine_version}"

  # Connection settings (STATIC - require reboot)
  parameter {
    name         = "max_connections"
    value        = var.max_connections
    apply_method = "pending-reboot"
  }

  # Logging settings (DYNAMIC - can apply immediately)
  parameter {
    name         = "log_statement"
    value        = var.log_statement
    apply_method = "immediate"
  }

  parameter {
    name         = "log_min_duration_statement"
    value        = var.log_min_duration_statement
    apply_method = "immediate"
  }

  # Performance settings (DYNAMIC - can apply immediately)
  parameter {
    name         = "random_page_cost"
    value        = "1.1"  # Optimized for SSD storage
    apply_method = "immediate"
  }

  tags = local.common_tags

  lifecycle {
    create_before_destroy = true
  }
}

#--------------------------------------------------------------
# RDS PostgreSQL Instance
#--------------------------------------------------------------
resource "aws_db_instance" "postgres" {
  identifier = local.db_identifier

  # Engine Configuration
  engine               = "postgres"
  engine_version       = var.engine_version
  instance_class       = var.instance_class
  parameter_group_name = aws_db_parameter_group.postgres.name

  # Storage Configuration
  allocated_storage     = var.allocated_storage
  max_allocated_storage = var.max_allocated_storage  # Enable storage autoscaling
  storage_type          = var.storage_type
  storage_encrypted     = true
  kms_key_id            = var.kms_key_id != "" ? var.kms_key_id : null

  # Database Configuration
  db_name  = var.database_name
  username = var.master_username
  password = random_password.master_password.result
  port     = 5432

  # Network Configuration
  db_subnet_group_name   = var.create_db_subnet_group ? aws_db_subnet_group.this[0].name : var.db_subnet_group_name
  vpc_security_group_ids = var.create_security_group ? [aws_security_group.rds[0].id] : var.security_group_ids
  publicly_accessible    = false  # NEVER expose RDS to public internet
  multi_az               = var.multi_az

  # Backup Configuration
  backup_retention_period   = var.backup_retention_period
  backup_window             = var.backup_window
  maintenance_window        = var.maintenance_window
  copy_tags_to_snapshot     = true
  delete_automated_backups  = var.environment == "prod" ? false : true
  skip_final_snapshot       = var.environment == "prod" ? false : true
  final_snapshot_identifier = var.environment == "prod" ? "${local.db_identifier}-final-${formatdate("YYYY-MM-DD-hhmm", timestamp())}" : null

  # Performance and Monitoring
  performance_insights_enabled          = var.performance_insights_enabled
  performance_insights_retention_period = var.performance_insights_enabled ? var.performance_insights_retention_period : null
  monitoring_interval                   = var.enhanced_monitoring_interval
  monitoring_role_arn                   = var.enhanced_monitoring_interval > 0 ? aws_iam_role.rds_monitoring[0].arn : null
  enabled_cloudwatch_logs_exports       = var.cloudwatch_logs_exports

  # IAM Database Authentication
  iam_database_authentication_enabled = var.iam_database_authentication_enabled

  # Deletion Protection (enabled for prod)
  deletion_protection = var.environment == "prod" ? true : var.deletion_protection

  # Auto Minor Version Upgrade
  auto_minor_version_upgrade = var.auto_minor_version_upgrade
  apply_immediately          = var.environment == "prod" ? false : var.apply_immediately

  tags = merge(local.common_tags, {
    Name = local.db_identifier
  })

  lifecycle {
    ignore_changes = [
      password,  # Ignore password changes after initial creation
      final_snapshot_identifier
    ]
  }
}

#--------------------------------------------------------------
# IAM Role for Enhanced Monitoring (Conditional)
#--------------------------------------------------------------
resource "aws_iam_role" "rds_monitoring" {
  count = var.enhanced_monitoring_interval > 0 ? 1 : 0

  name = "${var.environment}-rds-monitoring-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "monitoring.rds.amazonaws.com"
        }
      }
    ]
  })

  tags = local.common_tags
}

resource "aws_iam_role_policy_attachment" "rds_monitoring" {
  count = var.enhanced_monitoring_interval > 0 ? 1 : 0

  role       = aws_iam_role.rds_monitoring[0].name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonRDSEnhancedMonitoringRole"
}

#--------------------------------------------------------------
# Store Password in SSM Parameter Store (Secure)
#--------------------------------------------------------------
resource "aws_ssm_parameter" "db_password" {
  name        = "/${var.environment}/database/master_password"
  description = "Master password for ${local.db_identifier}"
  type        = "SecureString"
  value       = random_password.master_password.result
  key_id      = var.ssm_kms_key_id != "" ? var.ssm_kms_key_id : null

  tags = local.common_tags
}

resource "aws_ssm_parameter" "db_connection_string" {
  name        = "/${var.environment}/database/connection_string"
  description = "Database connection string for ${local.db_identifier}"
  type        = "SecureString"
  value       = "postgresql://${var.master_username}:${random_password.master_password.result}@${aws_db_instance.postgres.endpoint}/${var.database_name}"
  key_id      = var.ssm_kms_key_id != "" ? var.ssm_kms_key_id : null

  tags = local.common_tags
}

resource "aws_ssm_parameter" "db_host" {
  name        = "/${var.environment}/database/host"
  description = "Database host for ${local.db_identifier}"
  type        = "String"
  value       = aws_db_instance.postgres.address

  tags = local.common_tags
}

resource "aws_ssm_parameter" "db_port" {
  name        = "/${var.environment}/database/port"
  description = "Database port for ${local.db_identifier}"
  type        = "String"
  value       = tostring(aws_db_instance.postgres.port)

  tags = local.common_tags
}

resource "aws_ssm_parameter" "db_name" {
  name        = "/${var.environment}/database/name"
  description = "Database name for ${local.db_identifier}"
  type        = "String"
  value       = var.database_name

  tags = local.common_tags
}

resource "aws_ssm_parameter" "db_username" {
  name        = "/${var.environment}/database/username"
  description = "Database master username for ${local.db_identifier}"
  type        = "String"
  value       = var.master_username

  tags = local.common_tags
}

#--------------------------------------------------------------
# CloudWatch Alarms (Optional)
#--------------------------------------------------------------
resource "aws_cloudwatch_metric_alarm" "cpu_utilization_high" {
  count = var.create_cloudwatch_alarms ? 1 : 0

  alarm_name          = "${local.db_identifier}-cpu-utilization-high"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 3
  metric_name         = "CPUUtilization"
  namespace           = "AWS/RDS"
  period              = 300
  statistic           = "Average"
  threshold           = 80
  alarm_description   = "Average CPU utilization over 80% for 15 minutes"
  alarm_actions       = var.alarm_sns_topic_arns
  ok_actions          = var.alarm_sns_topic_arns

  dimensions = {
    DBInstanceIdentifier = aws_db_instance.postgres.identifier
  }

  tags = local.common_tags
}

resource "aws_cloudwatch_metric_alarm" "free_storage_low" {
  count = var.create_cloudwatch_alarms ? 1 : 0

  alarm_name          = "${local.db_identifier}-free-storage-low"
  comparison_operator = "LessThanThreshold"
  evaluation_periods  = 1
  metric_name         = "FreeStorageSpace"
  namespace           = "AWS/RDS"
  period              = 300
  statistic           = "Average"
  threshold           = var.allocated_storage * 1024 * 1024 * 1024 * 0.1  # 10% of allocated storage in bytes
  alarm_description   = "Free storage space below 10%"
  alarm_actions       = var.alarm_sns_topic_arns
  ok_actions          = var.alarm_sns_topic_arns

  dimensions = {
    DBInstanceIdentifier = aws_db_instance.postgres.identifier
  }

  tags = local.common_tags
}

resource "aws_cloudwatch_metric_alarm" "database_connections_high" {
  count = var.create_cloudwatch_alarms ? 1 : 0

  alarm_name          = "${local.db_identifier}-connections-high"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = "DatabaseConnections"
  namespace           = "AWS/RDS"
  period              = 300
  statistic           = "Average"
  threshold           = var.max_connections * 0.8  # 80% of max connections
  alarm_description   = "Database connections over 80% of max"
  alarm_actions       = var.alarm_sns_topic_arns
  ok_actions          = var.alarm_sns_topic_arns

  dimensions = {
    DBInstanceIdentifier = aws_db_instance.postgres.identifier
  }

  tags = local.common_tags
}
