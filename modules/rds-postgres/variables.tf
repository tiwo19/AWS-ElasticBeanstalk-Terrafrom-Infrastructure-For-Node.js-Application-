#--------------------------------------------------------------
# RDS PostgreSQL Module - Input Variables
#--------------------------------------------------------------

variable "environment" {
  description = "Environment name (e.g., dev, staging, prod)"
  type        = string
}

variable "project_name" {
  description = "Project name used for resource naming"
  type        = string
  default     = "clientvault"
}

variable "tags" {
  description = "Tags to apply to all resources"
  type        = map(string)
  default     = {}
}

#--------------------------------------------------------------
# Database Engine Configuration
#--------------------------------------------------------------

variable "engine_version" {
  description = "PostgreSQL engine version"
  type        = string
  default     = "16.4"  # Latest PostgreSQL 16 as of Dec 2024
}

variable "instance_class" {
  description = <<-EOT
    RDS instance class. Recommended:
    - Dev: db.t3.medium (2 vCPU, 4 GB RAM) ~$50/month
    - Staging: db.t3.medium or db.t3.large
    - Prod: db.r6g.large or higher (memory optimized)
  EOT
  type        = string
  default     = "db.t3.medium"
}

variable "multi_az" {
  description = <<-EOT
    Enable Multi-AZ deployment for high availability.
    - Dev: false (cost savings)
    - Staging: false or true
    - Prod: true (automatic failover)
  EOT
  type        = bool
  default     = false
}

#--------------------------------------------------------------
# Storage Configuration
#--------------------------------------------------------------

variable "allocated_storage" {
  description = "Allocated storage in GB"
  type        = number
  default     = 100
}

variable "max_allocated_storage" {
  description = "Maximum storage for autoscaling in GB (0 to disable)"
  type        = number
  default     = 500
}

variable "storage_type" {
  description = "Storage type: gp2, gp3, or io1"
  type        = string
  default     = "gp3"
}

variable "kms_key_id" {
  description = "KMS key ID for storage encryption (leave empty for AWS managed key)"
  type        = string
  default     = ""
}

#--------------------------------------------------------------
# Database Configuration
#--------------------------------------------------------------

variable "database_name" {
  description = "Name of the initial database to create"
  type        = string
  default     = "clientvault"
}

variable "master_username" {
  description = "Master username for the database"
  type        = string
  default     = "dbadmin"
}

#--------------------------------------------------------------
# Network Configuration
#--------------------------------------------------------------

variable "vpc_id" {
  description = "VPC ID where RDS will be deployed"
  type        = string
  default     = ""
}

variable "database_subnet_ids" {
  description = "List of database subnet IDs for the DB subnet group"
  type        = list(string)
  default     = []
}

variable "create_db_subnet_group" {
  description = "Create a new DB subnet group (false to use existing)"
  type        = bool
  default     = false
}

variable "db_subnet_group_name" {
  description = "Name of existing DB subnet group (if not creating new)"
  type        = string
  default     = ""
}

variable "create_security_group" {
  description = "Create a new security group for RDS (false to use existing)"
  type        = bool
  default     = false
}

variable "security_group_ids" {
  description = "List of existing security group IDs for RDS"
  type        = list(string)
  default     = []
}

variable "application_security_group_ids" {
  description = "List of application security group IDs allowed to connect (for new SG)"
  type        = list(string)
  default     = []
}

#--------------------------------------------------------------
# Backup Configuration
#--------------------------------------------------------------

variable "backup_retention_period" {
  description = "Number of days to retain automated backups (0-35)"
  type        = number
  default     = 7
}

variable "backup_window" {
  description = "Daily backup window in UTC (must not overlap with maintenance window)"
  type        = string
  default     = "03:00-04:00"  # 3-4 AM UTC
}

variable "maintenance_window" {
  description = "Weekly maintenance window in UTC"
  type        = string
  default     = "sun:04:00-sun:05:00"  # Sunday 4-5 AM UTC
}

#--------------------------------------------------------------
# Monitoring Configuration
#--------------------------------------------------------------

variable "performance_insights_enabled" {
  description = "Enable Performance Insights"
  type        = bool
  default     = true
}

variable "performance_insights_retention_period" {
  description = "Performance Insights retention period in days (7 or 731)"
  type        = number
  default     = 7  # Free tier
}

variable "enhanced_monitoring_interval" {
  description = "Enhanced monitoring interval in seconds (0, 1, 5, 10, 15, 30, 60)"
  type        = number
  default     = 60
}

variable "cloudwatch_logs_exports" {
  description = "List of log types to export to CloudWatch"
  type        = list(string)
  default     = ["postgresql", "upgrade"]
}

variable "create_cloudwatch_alarms" {
  description = "Create CloudWatch alarms for monitoring"
  type        = bool
  default     = false
}

variable "alarm_sns_topic_arns" {
  description = "SNS topic ARNs for CloudWatch alarm notifications"
  type        = list(string)
  default     = []
}

#--------------------------------------------------------------
# PostgreSQL Parameter Tuning
#--------------------------------------------------------------

variable "max_connections" {
  description = "Maximum number of database connections"
  type        = string
  default     = "100"
}

variable "shared_buffers" {
  description = "Shared buffer size (use '{DBInstanceClassMemory/4}' for 25% of RAM)"
  type        = string
  default     = "{DBInstanceClassMemory/4}"
}

variable "effective_cache_size" {
  description = "Effective cache size (use '{DBInstanceClassMemory*3/4}' for 75% of RAM)"
  type        = string
  default     = "{DBInstanceClassMemory*3/4}"
}

variable "log_statement" {
  description = "Which SQL statements to log: none, ddl, mod, all"
  type        = string
  default     = "ddl"
}

variable "log_min_duration_statement" {
  description = "Log statements taking longer than X ms (-1 to disable)"
  type        = string
  default     = "1000"  # Log queries taking > 1 second
}

#--------------------------------------------------------------
# Security Configuration
#--------------------------------------------------------------

variable "iam_database_authentication_enabled" {
  description = "Enable IAM database authentication"
  type        = bool
  default     = false
}

variable "deletion_protection" {
  description = "Enable deletion protection (auto-enabled for prod)"
  type        = bool
  default     = false
}

variable "ssm_kms_key_id" {
  description = "KMS key ID for SSM parameter encryption (leave empty for AWS managed key)"
  type        = string
  default     = ""
}

#--------------------------------------------------------------
# Operational Configuration
#--------------------------------------------------------------

variable "auto_minor_version_upgrade" {
  description = "Enable automatic minor version upgrades"
  type        = bool
  default     = true
}

variable "apply_immediately" {
  description = "Apply changes immediately (true for dev, false for prod)"
  type        = bool
  default     = true
}
