#--------------------------------------------------------------
# CloudFront Module - Input Variables
#--------------------------------------------------------------

#--------------------------------------------------------------
# Required Variables
#--------------------------------------------------------------

variable "environment" {
  description = "Environment name (e.g., dev, staging, prod)"
  type        = string
}

variable "project_name" {
  description = "Project name for resource naming"
  type        = string
}

variable "s3_bucket_name" {
  description = "Name of the S3 bucket to use as origin"
  type        = string
}

variable "s3_bucket_regional_domain_name" {
  description = "Regional domain name of the S3 bucket (e.g., bucket.s3.us-east-1.amazonaws.com)"
  type        = string
}

variable "s3_bucket_arn" {
  description = "ARN of the S3 bucket (for bucket policy)"
  type        = string
}

#--------------------------------------------------------------
# Optional - Domain & SSL
#--------------------------------------------------------------

variable "domain_name" {
  description = "Custom domain name for the distribution (e.g., app.example.com)"
  type        = string
  default     = ""
}

variable "acm_certificate_arn" {
  description = "ARN of ACM certificate for HTTPS. Must be in us-east-1 for CloudFront."
  type        = string
  default     = ""
}

variable "minimum_protocol_version" {
  description = "Minimum TLS version. Recommended: TLSv1.2_2021"
  type        = string
  default     = "TLSv1.2_2021"
}

#--------------------------------------------------------------
# Optional - Route 53
#--------------------------------------------------------------

variable "create_route53_record" {
  description = "Create Route 53 DNS record for the distribution"
  type        = bool
  default     = false
}

variable "route53_zone_id" {
  description = "Route 53 hosted zone ID"
  type        = string
  default     = ""
}

#--------------------------------------------------------------
# Optional - Cache Settings
#--------------------------------------------------------------

variable "price_class" {
  description = <<-EOT
    CloudFront price class. Options:
    - PriceClass_All: All edge locations (best performance)
    - PriceClass_200: Most edge locations
    - PriceClass_100: North America, Europe only (lowest cost)
  EOT
  type        = string
  default     = "PriceClass_100"  # Cost-effective for dev
}

variable "cache_policy_id" {
  description = "Custom cache policy ID. Leave empty to use Managed-CachingOptimized"
  type        = string
  default     = ""
}

variable "origin_request_policy_id" {
  description = "Custom origin request policy ID. Leave empty to use Managed-CORS-S3Origin"
  type        = string
  default     = ""
}

variable "response_headers_policy_id" {
  description = "Custom response headers policy ID. Leave empty to create one or use managed policy"
  type        = string
  default     = ""
}

variable "viewer_protocol_policy" {
  description = "Protocol policy for viewers. Options: allow-all, https-only, redirect-to-https"
  type        = string
  default     = "redirect-to-https"
}

variable "enable_static_asset_caching" {
  description = "Enable optimized caching for /static/* and /assets/* paths"
  type        = bool
  default     = true
}

variable "error_caching_min_ttl" {
  description = "Minimum TTL for error responses in seconds"
  type        = number
  default     = 10
}

#--------------------------------------------------------------
# Optional - Origin Shield
#--------------------------------------------------------------

variable "enable_origin_shield" {
  description = "Enable Origin Shield for additional caching layer"
  type        = bool
  default     = false
}

variable "origin_shield_region" {
  description = "AWS region for Origin Shield"
  type        = string
  default     = "us-east-1"
}

#--------------------------------------------------------------
# Optional - Security Headers
#--------------------------------------------------------------

variable "create_security_headers_policy" {
  description = "Create custom security headers policy"
  type        = bool
  default     = true
}

variable "cors_allowed_origins" {
  description = "Allowed origins for CORS"
  type        = list(string)
  default     = ["*"]
}

variable "content_security_policy" {
  description = <<-EOT
    Content-Security-Policy header value. Example:
    "default-src 'self'; script-src 'self' 'unsafe-inline'; style-src 'self' 'unsafe-inline'"
  EOT
  type        = string
  default     = ""
}

variable "custom_headers" {
  description = "Custom headers to add to responses"
  type = list(object({
    header   = string
    value    = string
    override = bool
  }))
  default = []
}

#--------------------------------------------------------------
# Optional - Geo Restrictions
#--------------------------------------------------------------

variable "geo_restriction_type" {
  description = "Type of geo restriction: none, whitelist, or blacklist"
  type        = string
  default     = "none"
}

variable "geo_restriction_locations" {
  description = "List of country codes for geo restriction"
  type        = list(string)
  default     = []
}

#--------------------------------------------------------------
# Optional - Logging
#--------------------------------------------------------------

variable "enable_logging" {
  description = "Enable access logging"
  type        = bool
  default     = false
}

variable "logging_bucket" {
  description = "S3 bucket for access logs (must have ACL enabled)"
  type        = string
  default     = ""
}

variable "logging_prefix" {
  description = "Prefix for log files"
  type        = string
  default     = ""
}

variable "logging_include_cookies" {
  description = "Include cookies in access logs"
  type        = bool
  default     = false
}

#--------------------------------------------------------------
# Optional - WAF
#--------------------------------------------------------------

variable "web_acl_id" {
  description = "WAF Web ACL ID to associate with the distribution"
  type        = string
  default     = ""
}

#--------------------------------------------------------------
# Optional - CloudFront Functions
#--------------------------------------------------------------

variable "viewer_request_function_arn" {
  description = "ARN of CloudFront function for viewer-request events"
  type        = string
  default     = ""
}

#--------------------------------------------------------------
# Optional - Cache Invalidation
#--------------------------------------------------------------

variable "enable_auto_invalidation" {
  description = "Enable automatic cache invalidation"
  type        = bool
  default     = false
}

variable "invalidation_trigger" {
  description = "Value that triggers invalidation when changed (e.g., deployment timestamp)"
  type        = string
  default     = ""
}

#--------------------------------------------------------------
# Tags
#--------------------------------------------------------------

variable "tags" {
  description = "Tags to apply to all resources"
  type        = map(string)
  default     = {}
}
