#--------------------------------------------------------------
# RDS PostgreSQL Module - Outputs
#--------------------------------------------------------------

#--------------------------------------------------------------
# Instance Information
#--------------------------------------------------------------

output "db_instance_id" {
  description = "RDS instance ID"
  value       = aws_db_instance.postgres.id
}

output "db_instance_identifier" {
  description = "RDS instance identifier"
  value       = aws_db_instance.postgres.identifier
}

output "db_instance_arn" {
  description = "ARN of the RDS instance"
  value       = aws_db_instance.postgres.arn
}

output "db_instance_resource_id" {
  description = "Resource ID of the RDS instance (for IAM authentication)"
  value       = aws_db_instance.postgres.resource_id
}

output "db_instance_status" {
  description = "Current status of the RDS instance"
  value       = aws_db_instance.postgres.status
}

#--------------------------------------------------------------
# Connection Information
#--------------------------------------------------------------

output "db_endpoint" {
  description = "Connection endpoint (host:port)"
  value       = aws_db_instance.postgres.endpoint
}

output "db_address" {
  description = "Hostname of the RDS instance"
  value       = aws_db_instance.postgres.address
}

output "db_port" {
  description = "Database port"
  value       = aws_db_instance.postgres.port
}

output "db_name" {
  description = "Name of the default database"
  value       = aws_db_instance.postgres.db_name
}

output "db_username" {
  description = "Master username"
  value       = aws_db_instance.postgres.username
  sensitive   = true
}

#--------------------------------------------------------------
# SSM Parameter Paths
#--------------------------------------------------------------

output "ssm_parameter_password_path" {
  description = "SSM parameter path for database password"
  value       = aws_ssm_parameter.db_password.name
}

output "ssm_parameter_connection_string_path" {
  description = "SSM parameter path for database connection string"
  value       = aws_ssm_parameter.db_connection_string.name
}

output "ssm_parameter_host_path" {
  description = "SSM parameter path for database host"
  value       = aws_ssm_parameter.db_host.name
}

#--------------------------------------------------------------
# Network Information
#--------------------------------------------------------------

output "db_subnet_group_name" {
  description = "Name of the DB subnet group"
  value       = var.create_db_subnet_group ? aws_db_subnet_group.this[0].name : var.db_subnet_group_name
}

output "db_security_group_id" {
  description = "ID of the RDS security group (if created)"
  value       = var.create_security_group ? aws_security_group.rds[0].id : null
}

output "db_availability_zone" {
  description = "Availability zone of the RDS instance"
  value       = aws_db_instance.postgres.availability_zone
}

#--------------------------------------------------------------
# Storage Information
#--------------------------------------------------------------

output "db_allocated_storage" {
  description = "Allocated storage in GB"
  value       = aws_db_instance.postgres.allocated_storage
}

output "db_storage_type" {
  description = "Storage type"
  value       = aws_db_instance.postgres.storage_type
}

output "db_storage_encrypted" {
  description = "Whether storage is encrypted"
  value       = aws_db_instance.postgres.storage_encrypted
}

#--------------------------------------------------------------
# Configuration Information
#--------------------------------------------------------------

output "db_engine_version" {
  description = "Running PostgreSQL version"
  value       = aws_db_instance.postgres.engine_version
}

output "db_instance_class" {
  description = "Instance class"
  value       = aws_db_instance.postgres.instance_class
}

output "db_multi_az" {
  description = "Whether Multi-AZ is enabled"
  value       = aws_db_instance.postgres.multi_az
}

output "db_parameter_group_name" {
  description = "Name of the parameter group"
  value       = aws_db_parameter_group.postgres.name
}

#--------------------------------------------------------------
# Backup Information
#--------------------------------------------------------------

output "db_backup_retention_period" {
  description = "Backup retention period in days"
  value       = aws_db_instance.postgres.backup_retention_period
}

output "db_backup_window" {
  description = "Backup window"
  value       = aws_db_instance.postgres.backup_window
}

output "db_maintenance_window" {
  description = "Maintenance window"
  value       = aws_db_instance.postgres.maintenance_window
}

#--------------------------------------------------------------
# Monitoring Information
#--------------------------------------------------------------

output "performance_insights_enabled" {
  description = "Whether Performance Insights is enabled"
  value       = aws_db_instance.postgres.performance_insights_enabled
}

output "enhanced_monitoring_arn" {
  description = "ARN of the enhanced monitoring IAM role"
  value       = var.enhanced_monitoring_interval > 0 ? aws_iam_role.rds_monitoring[0].arn : null
}

#--------------------------------------------------------------
# Connection String Outputs (for application configuration)
#--------------------------------------------------------------

output "connection_string_template" {
  description = "Connection string template (password from SSM)"
  value       = "postgresql://${var.master_username}:<PASSWORD>@${aws_db_instance.postgres.address}:${aws_db_instance.postgres.port}/${var.database_name}"
}

output "jdbc_connection_string" {
  description = "JDBC connection string template"
  value       = "jdbc:postgresql://${aws_db_instance.postgres.address}:${aws_db_instance.postgres.port}/${var.database_name}"
}
