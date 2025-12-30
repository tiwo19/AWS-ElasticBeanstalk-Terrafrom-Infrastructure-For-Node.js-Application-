#--------------------------------------------------------------
# CloudFront Module - Outputs
#--------------------------------------------------------------

#--------------------------------------------------------------
# Distribution Outputs
#--------------------------------------------------------------

output "distribution_id" {
  description = "CloudFront distribution ID"
  value       = aws_cloudfront_distribution.frontend.id
}

output "distribution_arn" {
  description = "CloudFront distribution ARN"
  value       = aws_cloudfront_distribution.frontend.arn
}

output "distribution_domain_name" {
  description = "CloudFront distribution domain name (e.g., d1234.cloudfront.net)"
  value       = aws_cloudfront_distribution.frontend.domain_name
}

output "distribution_hosted_zone_id" {
  description = "CloudFront distribution Route 53 zone ID"
  value       = aws_cloudfront_distribution.frontend.hosted_zone_id
}

output "distribution_status" {
  description = "CloudFront distribution status"
  value       = aws_cloudfront_distribution.frontend.status
}

#--------------------------------------------------------------
# URL Outputs
#--------------------------------------------------------------

output "cloudfront_url" {
  description = "CloudFront URL (HTTPS)"
  value       = "https://${aws_cloudfront_distribution.frontend.domain_name}"
}

output "custom_domain_url" {
  description = "Custom domain URL (if configured)"
  value       = var.domain_name != "" ? "https://${var.domain_name}" : null
}

output "frontend_url" {
  description = "Primary frontend URL (custom domain if set, otherwise CloudFront)"
  value       = var.domain_name != "" ? "https://${var.domain_name}" : "https://${aws_cloudfront_distribution.frontend.domain_name}"
}

#--------------------------------------------------------------
# Origin Access Control
#--------------------------------------------------------------

output "origin_access_control_id" {
  description = "Origin Access Control ID"
  value       = aws_cloudfront_origin_access_control.frontend.id
}

#--------------------------------------------------------------
# S3 Bucket Policy
#--------------------------------------------------------------

output "s3_bucket_policy_json" {
  description = "S3 bucket policy JSON allowing CloudFront access. Apply this to your S3 bucket."
  value       = data.aws_iam_policy_document.s3_bucket_policy.json
}

#--------------------------------------------------------------
# Route 53 Records
#--------------------------------------------------------------

output "route53_record_name" {
  description = "Route 53 record name (if created)"
  value       = var.create_route53_record && var.route53_zone_id != "" ? aws_route53_record.frontend[0].name : null
}

output "route53_record_fqdn" {
  description = "Route 53 record FQDN (if created)"
  value       = var.create_route53_record && var.route53_zone_id != "" ? aws_route53_record.frontend[0].fqdn : null
}

#--------------------------------------------------------------
# Configuration Summary
#--------------------------------------------------------------

output "configuration" {
  description = "CloudFront configuration summary"
  value = {
    distribution_id       = aws_cloudfront_distribution.frontend.id
    domain_name           = aws_cloudfront_distribution.frontend.domain_name
    custom_domain         = var.domain_name
    price_class           = var.price_class
    protocol_policy       = var.viewer_protocol_policy
    origin_shield_enabled = var.enable_origin_shield
    waf_enabled           = var.web_acl_id != ""
    logging_enabled       = var.enable_logging
  }
}

#--------------------------------------------------------------
# Cache Invalidation Command
#--------------------------------------------------------------

output "invalidation_command" {
  description = "AWS CLI command to invalidate all cached content"
  value       = "aws cloudfront create-invalidation --distribution-id ${aws_cloudfront_distribution.frontend.id} --paths '/*'"
}

#--------------------------------------------------------------
# Integration Outputs (for other modules)
#--------------------------------------------------------------

output "for_s3_module" {
  description = "Values to pass to S3 module for bucket policy"
  value = {
    distribution_arn = aws_cloudfront_distribution.frontend.arn
    oac_id           = aws_cloudfront_origin_access_control.frontend.id
  }
}
