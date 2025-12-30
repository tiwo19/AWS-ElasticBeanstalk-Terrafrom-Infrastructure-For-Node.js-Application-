#--------------------------------------------------------------
# IAM Module - Input Variables
#--------------------------------------------------------------

variable "environment" {
  description = "Environment name (e.g., dev, staging, prod). Must be explicitly set."
  type        = string

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Environment must be one of: dev, staging, prod."
  }
}

variable "aws_region" {
  description = "AWS region for resource ARN construction"
  type        = string

  validation {
    condition     = can(regex("^[a-z]{2}-[a-z]+-[0-9]$", var.aws_region))
    error_message = "AWS region must be a valid format (e.g., us-east-1, eu-west-2)."
  }
}

variable "aws_account_id" {
  description = "AWS Account ID for constructing ARNs. Required for scoped IAM policies."
  type        = string

  validation {
    condition     = can(regex("^[0-9]{12}$", var.aws_account_id))
    error_message = "AWS Account ID must be a 12-digit number."
  }
}

variable "s3_bucket_arns" {
  description = "List of S3 bucket ARNs to grant access to. Required for least-privilege access."
  type        = list(string)
  default     = []

  validation {
    condition     = alltrue([for arn in var.s3_bucket_arns : can(regex("^arn:aws:s3:::", arn))])
    error_message = "All S3 bucket ARNs must be valid (format: arn:aws:s3:::bucket-name)."
  }
}

variable "cloudwatch_log_group_arns" {
  description = "List of CloudWatch Log Group ARNs for scoped logging permissions"
  type        = list(string)
  default     = []

  validation {
    condition     = alltrue([for arn in var.cloudwatch_log_group_arns : can(regex("^arn:aws:logs:", arn))])
    error_message = "All CloudWatch Log Group ARNs must be valid."
  }
}

variable "rds_resource_id" {
  description = "Resource ID of the RDS instance for IAM authentication (e.g., db-ABCDEFGHIJKLMNOP)"
  type        = string
  default     = ""

  validation {
    condition     = var.rds_resource_id == "" || can(regex("^db-[A-Z0-9]+$", var.rds_resource_id))
    error_message = "RDS Resource ID must be in format db-XXXX or empty string."
  }
}

variable "enable_rds_iam_auth" {
  description = "Enable IAM authentication for RDS. Requires rds_resource_id to be set."
  type        = bool
  default     = false
}

variable "ssm_parameter_path_prefix" {
  description = "SSM Parameter Store path prefix for secrets access (e.g., /myapp/prod)"
  type        = string
  default     = ""
}

variable "tags" {
  description = "Tags to apply to all resources"
  type        = map(string)
  default     = {}
}

#--------------------------------------------------------------
# Optional Feature Flags
#--------------------------------------------------------------

variable "create_eb_worker_role" {
  description = "Whether to attach worker tier policy (for background job processing)"
  type        = bool
  default     = true
}

variable "create_multicontainer_docker_role" {
  description = "Whether to attach multicontainer Docker policy"
  type        = bool
  default     = false
}
