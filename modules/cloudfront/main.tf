#--------------------------------------------------------------
# CloudFront Module
#--------------------------------------------------------------
# This module creates a CloudFront distribution for serving
# the React frontend from S3 with:
# - Origin Access Control (OAC) for secure S3 access
# - SPA routing (404 → index.html)
# - Caching optimization for static assets
# - Optional custom domain with ACM certificate
# - Security headers
#--------------------------------------------------------------

locals {
  common_tags = merge(var.tags, {
    Module    = "cloudfront"
    ManagedBy = "terraform"
  })

  # S3 origin ID
  s3_origin_id = "S3-${var.s3_bucket_name}"

  # Default root object
  default_root_object = "index.html"
}

#--------------------------------------------------------------
# Origin Access Control (OAC)
#--------------------------------------------------------------
# OAC is the modern replacement for Origin Access Identity (OAI)
# It provides secure access to S3 without making the bucket public
#--------------------------------------------------------------
resource "aws_cloudfront_origin_access_control" "frontend" {
  name                              = "${var.project_name}-${var.environment}-oac"
  description                       = "OAC for ${var.project_name} frontend S3 bucket"
  origin_access_control_origin_type = "s3"
  signing_behavior                  = "always"
  signing_protocol                  = "sigv4"
}

#--------------------------------------------------------------
# CloudFront Distribution
#--------------------------------------------------------------
resource "aws_cloudfront_distribution" "frontend" {
  enabled             = true
  is_ipv6_enabled     = true
  comment             = "${var.project_name} ${var.environment} frontend distribution"
  default_root_object = local.default_root_object
  price_class         = var.price_class
  http_version        = "http2and3"

  # Custom domain (if provided)
  aliases = var.domain_name != "" ? [var.domain_name] : []

  #------------------------------------------------------------
  # S3 Origin Configuration
  #------------------------------------------------------------
  origin {
    domain_name              = var.s3_bucket_regional_domain_name
    origin_id                = local.s3_origin_id
    origin_access_control_id = aws_cloudfront_origin_access_control.frontend.id

    # Origin shield for additional caching layer (optional)
    dynamic "origin_shield" {
      for_each = var.enable_origin_shield ? [1] : []
      content {
        enabled              = true
        origin_shield_region = var.origin_shield_region
      }
    }
  }

  #------------------------------------------------------------
  # Default Cache Behavior (for HTML/dynamic content)
  #------------------------------------------------------------
  default_cache_behavior {
    allowed_methods  = ["GET", "HEAD", "OPTIONS"]
    cached_methods   = ["GET", "HEAD"]
    target_origin_id = local.s3_origin_id

    # Use managed cache policy for S3
    cache_policy_id          = var.cache_policy_id != "" ? var.cache_policy_id : data.aws_cloudfront_cache_policy.caching_optimized.id
    origin_request_policy_id = var.origin_request_policy_id != "" ? var.origin_request_policy_id : data.aws_cloudfront_origin_request_policy.cors_s3.id

    # Response headers policy (security headers)
    response_headers_policy_id = var.response_headers_policy_id != "" ? var.response_headers_policy_id : (
      var.create_security_headers_policy ? aws_cloudfront_response_headers_policy.security_headers[0].id : data.aws_cloudfront_response_headers_policy.cors_preflight[0].id
    )

    viewer_protocol_policy = var.viewer_protocol_policy
    compress               = true

    # Function associations (optional)
    dynamic "function_association" {
      for_each = var.viewer_request_function_arn != "" ? [1] : []
      content {
        event_type   = "viewer-request"
        function_arn = var.viewer_request_function_arn
      }
    }
  }

  #------------------------------------------------------------
  # Cache Behavior for Static Assets (JS, CSS, Images)
  # Longer TTL for immutable assets with content hashes
  #------------------------------------------------------------
  dynamic "ordered_cache_behavior" {
    for_each = var.enable_static_asset_caching ? [1] : []
    content {
      path_pattern     = "/static/*"
      allowed_methods  = ["GET", "HEAD"]
      cached_methods   = ["GET", "HEAD"]
      target_origin_id = local.s3_origin_id

      cache_policy_id          = data.aws_cloudfront_cache_policy.caching_optimized.id
      origin_request_policy_id = data.aws_cloudfront_origin_request_policy.cors_s3.id

      viewer_protocol_policy = var.viewer_protocol_policy
      compress               = true

      # TTL settings for static assets (1 year for hashed files)
      min_ttl     = 31536000  # 1 year
      default_ttl = 31536000
      max_ttl     = 31536000
    }
  }

  # Cache behavior for assets folder
  dynamic "ordered_cache_behavior" {
    for_each = var.enable_static_asset_caching ? [1] : []
    content {
      path_pattern     = "/assets/*"
      allowed_methods  = ["GET", "HEAD"]
      cached_methods   = ["GET", "HEAD"]
      target_origin_id = local.s3_origin_id

      cache_policy_id          = data.aws_cloudfront_cache_policy.caching_optimized.id
      origin_request_policy_id = data.aws_cloudfront_origin_request_policy.cors_s3.id

      viewer_protocol_policy = var.viewer_protocol_policy
      compress               = true

      min_ttl     = 86400     # 1 day minimum
      default_ttl = 604800    # 1 week
      max_ttl     = 31536000  # 1 year max
    }
  }

  #------------------------------------------------------------
  # Custom Error Responses (SPA Routing)
  #------------------------------------------------------------
  # React Router needs 404s to return index.html for client-side routing
  custom_error_response {
    error_code            = 403
    response_code         = 200
    response_page_path    = "/index.html"
    error_caching_min_ttl = var.error_caching_min_ttl
  }

  custom_error_response {
    error_code            = 404
    response_code         = 200
    response_page_path    = "/index.html"
    error_caching_min_ttl = var.error_caching_min_ttl
  }

  #------------------------------------------------------------
  # Geo Restrictions
  #------------------------------------------------------------
  restrictions {
    geo_restriction {
      restriction_type = var.geo_restriction_type
      locations        = var.geo_restriction_locations
    }
  }

  #------------------------------------------------------------
  # SSL/TLS Certificate
  #------------------------------------------------------------
  viewer_certificate {
    # Use custom certificate if domain is provided
    acm_certificate_arn            = var.acm_certificate_arn
    ssl_support_method             = var.acm_certificate_arn != "" ? "sni-only" : null
    minimum_protocol_version       = var.acm_certificate_arn != "" ? var.minimum_protocol_version : null
    cloudfront_default_certificate = var.acm_certificate_arn == ""
  }

  #------------------------------------------------------------
  # Logging (Optional)
  #------------------------------------------------------------
  dynamic "logging_config" {
    for_each = var.enable_logging && var.logging_bucket != "" ? [1] : []
    content {
      include_cookies = var.logging_include_cookies
      bucket          = var.logging_bucket
      prefix          = var.logging_prefix != "" ? var.logging_prefix : "${var.project_name}/${var.environment}/"
    }
  }

  #------------------------------------------------------------
  # Web Application Firewall (Optional)
  #------------------------------------------------------------
  web_acl_id = var.web_acl_id

  tags = merge(local.common_tags, {
    Name        = "${var.project_name}-${var.environment}-cdn"
    Environment = var.environment
  })

  # Wait for distribution to deploy
  depends_on = [aws_cloudfront_origin_access_control.frontend]
}

#--------------------------------------------------------------
# Data Sources - Managed Policies
#--------------------------------------------------------------

# Managed cache policy: CachingOptimized
data "aws_cloudfront_cache_policy" "caching_optimized" {
  name = "Managed-CachingOptimized"
}

# Managed cache policy: CachingDisabled (for dynamic content)
data "aws_cloudfront_cache_policy" "caching_disabled" {
  name = "Managed-CachingDisabled"
}

# Managed origin request policy: CORS-S3Origin
data "aws_cloudfront_origin_request_policy" "cors_s3" {
  name = "Managed-CORS-S3Origin"
}

# Managed response headers policy: CORS-with-preflight
data "aws_cloudfront_response_headers_policy" "cors_preflight" {
  count = var.create_security_headers_policy ? 0 : 1
  name  = "Managed-CORS-with-preflight-and-SecurityHeadersPolicy"
}

#--------------------------------------------------------------
# Custom Security Headers Policy (Optional)
#--------------------------------------------------------------
resource "aws_cloudfront_response_headers_policy" "security_headers" {
  count = var.create_security_headers_policy ? 1 : 0

  name    = "${var.project_name}-${var.environment}-security-headers"
  comment = "Security headers for ${var.project_name} ${var.environment}"

  # CORS headers
  cors_config {
    access_control_allow_credentials = false

    access_control_allow_headers {
      items = ["*"]
    }

    access_control_allow_methods {
      items = ["GET", "HEAD", "OPTIONS"]
    }

    access_control_allow_origins {
      items = var.cors_allowed_origins
    }

    access_control_max_age_sec = 86400
    origin_override            = true
  }

  # Security headers
  security_headers_config {
    # Content-Type-Options
    content_type_options {
      override = true
    }

    # Frame-Options (prevent clickjacking)
    frame_options {
      frame_option = "DENY"
      override     = true
    }

    # Referrer-Policy
    referrer_policy {
      referrer_policy = "strict-origin-when-cross-origin"
      override        = true
    }

    # Strict-Transport-Security (HSTS)
    strict_transport_security {
      access_control_max_age_sec = 31536000  # 1 year
      include_subdomains         = true
      preload                    = true
      override                   = true
    }

    # XSS-Protection
    xss_protection {
      mode_block = true
      protection = true
      override   = true
    }

    # Content-Security-Policy
    dynamic "content_security_policy" {
      for_each = var.content_security_policy != "" ? [1] : []
      content {
        content_security_policy = var.content_security_policy
        override                = true
      }
    }
  }

  # Custom headers
  dynamic "custom_headers_config" {
    for_each = length(var.custom_headers) > 0 ? [1] : []
    content {
      dynamic "items" {
        for_each = var.custom_headers
        content {
          header   = items.value.header
          value    = items.value.value
          override = items.value.override
        }
      }
    }
  }
}

#--------------------------------------------------------------
# S3 Bucket Policy for CloudFront OAC
#--------------------------------------------------------------
# This policy allows CloudFront to read from the S3 bucket
# Must be applied to the S3 bucket (done in S3 module or here)
#--------------------------------------------------------------
data "aws_iam_policy_document" "s3_bucket_policy" {
  statement {
    sid    = "AllowCloudFrontServicePrincipal"
    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = ["cloudfront.amazonaws.com"]
    }

    actions   = ["s3:GetObject"]
    resources = ["${var.s3_bucket_arn}/*"]

    condition {
      test     = "StringEquals"
      variable = "AWS:SourceArn"
      values   = [aws_cloudfront_distribution.frontend.arn]
    }
  }
}

# Output the policy for the S3 module to use
output "s3_bucket_policy_json" {
  description = "S3 bucket policy JSON to allow CloudFront access"
  value       = data.aws_iam_policy_document.s3_bucket_policy.json
}

#--------------------------------------------------------------
# Route 53 Record (Optional - if domain provided)
#--------------------------------------------------------------
resource "aws_route53_record" "frontend" {
  count = var.create_route53_record && var.route53_zone_id != "" ? 1 : 0

  zone_id = var.route53_zone_id
  name    = var.domain_name
  type    = "A"

  alias {
    name                   = aws_cloudfront_distribution.frontend.domain_name
    zone_id                = aws_cloudfront_distribution.frontend.hosted_zone_id
    evaluate_target_health = false
  }
}

# IPv6 AAAA record
resource "aws_route53_record" "frontend_ipv6" {
  count = var.create_route53_record && var.route53_zone_id != "" ? 1 : 0

  zone_id = var.route53_zone_id
  name    = var.domain_name
  type    = "AAAA"

  alias {
    name                   = aws_cloudfront_distribution.frontend.domain_name
    zone_id                = aws_cloudfront_distribution.frontend.hosted_zone_id
    evaluate_target_health = false
  }
}

#--------------------------------------------------------------
# CloudFront Invalidation (Optional - via null_resource)
#--------------------------------------------------------------
# This creates an invalidation when triggered
# Useful after deployments to clear cached content
#--------------------------------------------------------------
resource "null_resource" "cache_invalidation" {
  count = var.enable_auto_invalidation ? 1 : 0

  triggers = {
    invalidation_trigger = var.invalidation_trigger
  }

  provisioner "local-exec" {
    command = <<-EOT
      aws cloudfront create-invalidation \
        --distribution-id ${aws_cloudfront_distribution.frontend.id} \
        --paths "/*"
    EOT
  }

  depends_on = [aws_cloudfront_distribution.frontend]
}
