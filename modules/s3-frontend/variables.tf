#--------------------------------------------------------------
# S3 Frontend Module - Input Variables
#--------------------------------------------------------------

variable "environment" {
  description = "Environment name (e.g., dev, staging, prod)"
  type        = string
}

variable "project_name" {
  description = "Project name used for bucket naming"
  type        = string
  default     = "clientvault"
}

variable "tags" {
  description = "Tags to apply to all resources"
  type        = map(string)
  default     = {}
}

#--------------------------------------------------------------
# Frontend Bucket Variables
#--------------------------------------------------------------

variable "allowed_origins" {
  description = <<-EOT
    List of allowed origins for CORS configuration.
    For production, specify your CloudFront/custom domains:
    - https://your-cloudfront-domain.cloudfront.net
    - https://your-custom-domain.com
    For development, you may include http://localhost:5173
  EOT
  type        = list(string)
  default     = ["*"]
}

variable "cors_max_age_seconds" {
  description = "How long browsers should cache CORS preflight results (in seconds)"
  type        = number
  default     = 86400  # 24 hours - reduces preflight OPTIONS requests
}

variable "frontend_version_retention_days" {
  description = "Number of days to retain old versions of frontend assets"
  type        = number
  default     = 30
}

variable "cloudfront_distribution_arn" {
  description = "ARN of the CloudFront distribution for bucket policy (leave empty to skip policy)"
  type        = string
  default     = ""
}

#--------------------------------------------------------------
# Documents Bucket Variables
#--------------------------------------------------------------

variable "documents_kms_key_arn" {
  description = "ARN of KMS key for document encryption (leave empty for SSE-S3)"
  type        = string
  default     = ""
}

variable "documents_version_retention_days" {
  description = "Number of days to retain old versions of documents"
  type        = number
  default     = 365
}

variable "documents_transition_days" {
  description = "Number of days before transitioning old versions to STANDARD_IA"
  type        = number
  default     = 30
}

variable "enable_intelligent_tiering" {
  description = "Enable intelligent tiering for documents bucket"
  type        = bool
  default     = false
}

variable "documents_access_role_arns" {
  description = "List of IAM role ARNs allowed to access the documents bucket"
  type        = list(string)
  default     = []
}
