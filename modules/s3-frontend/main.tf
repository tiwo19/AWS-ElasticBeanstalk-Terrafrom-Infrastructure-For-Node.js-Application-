#--------------------------------------------------------------
# S3 Frontend Module - Static Website & Documents Storage
#--------------------------------------------------------------
# This module creates two S3 buckets:
# 1. Frontend bucket for React static assets (served via CloudFront)
# 2. Documents bucket for secure document/evidence storage
#--------------------------------------------------------------

locals {
  common_tags = merge(var.tags, {
    Module      = "s3-frontend"
    Environment = var.environment
    ManagedBy   = "terraform"
  })

  frontend_bucket_name  = "${var.project_name}-${var.environment}-frontend"
  documents_bucket_name = "${var.project_name}-${var.environment}-documents"
}

#--------------------------------------------------------------
# Frontend S3 Bucket - Static React Assets
#--------------------------------------------------------------
resource "aws_s3_bucket" "frontend" {
  bucket = local.frontend_bucket_name

  tags = merge(local.common_tags, {
    Name    = local.frontend_bucket_name
    Purpose = "frontend-static-assets"
  })
}

# Enable versioning for rollback capability
resource "aws_s3_bucket_versioning" "frontend" {
  bucket = aws_s3_bucket.frontend.id

  versioning_configuration {
    status = "Enabled"
  }
}

# Block all public access (CloudFront will use OAC)
resource "aws_s3_bucket_public_access_block" "frontend" {
  bucket = aws_s3_bucket.frontend.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Enable static website hosting configuration
resource "aws_s3_bucket_website_configuration" "frontend" {
  bucket = aws_s3_bucket.frontend.id

  index_document {
    suffix = "index.html"
  }

  error_document {
    key = "index.html"  # SPA fallback for client-side routing
  }
}

# Server-side encryption for frontend bucket
resource "aws_s3_bucket_server_side_encryption_configuration" "frontend" {
  bucket = aws_s3_bucket.frontend.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
    bucket_key_enabled = true
  }
}

# CORS configuration for frontend bucket
# Required for fonts, images, and other static assets requested cross-origin
resource "aws_s3_bucket_cors_configuration" "frontend" {
  bucket = aws_s3_bucket.frontend.id

  cors_rule {
    id              = "frontend-cors-rule"
    allowed_headers = ["*"]
    allowed_methods = ["GET", "HEAD"]
    allowed_origins = var.allowed_origins
    expose_headers = [
      "ETag",
      "Content-Length",
      "Content-Type",
      "Cache-Control",
      "Last-Modified"
    ]
    max_age_seconds = var.cors_max_age_seconds
  }
}

# Lifecycle rules for frontend bucket - cleanup old versions
resource "aws_s3_bucket_lifecycle_configuration" "frontend" {
  bucket = aws_s3_bucket.frontend.id

  rule {
    id     = "cleanup-old-versions"
    status = "Enabled"

    # Empty filter applies rule to all objects
    filter {}

    noncurrent_version_expiration {
      noncurrent_days = var.frontend_version_retention_days
    }

    # Clean up incomplete multipart uploads
    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }
}

# Bucket policy for CloudFront OAC access (placeholder)
# This will be updated when CloudFront distribution is created
resource "aws_s3_bucket_policy" "frontend" {
  count  = var.cloudfront_distribution_arn != "" ? 1 : 0
  bucket = aws_s3_bucket.frontend.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowCloudFrontServicePrincipal"
        Effect = "Allow"
        Principal = {
          Service = "cloudfront.amazonaws.com"
        }
        Action   = "s3:GetObject"
        Resource = "${aws_s3_bucket.frontend.arn}/*"
        Condition = {
          StringEquals = {
            "AWS:SourceArn" = var.cloudfront_distribution_arn
          }
        }
      }
    ]
  })
}

#--------------------------------------------------------------
# Documents S3 Bucket - Secure Document Storage
#--------------------------------------------------------------
resource "aws_s3_bucket" "documents" {
  bucket = local.documents_bucket_name

  tags = merge(local.common_tags, {
    Name    = local.documents_bucket_name
    Purpose = "document-storage"
  })
}

# Enable versioning for document version history
resource "aws_s3_bucket_versioning" "documents" {
  bucket = aws_s3_bucket.documents.id

  versioning_configuration {
    status = "Enabled"
  }
}

# Block all public access - documents are private
resource "aws_s3_bucket_public_access_block" "documents" {
  bucket = aws_s3_bucket.documents.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Server-side encryption for documents (SSE-S3 or SSE-KMS)
resource "aws_s3_bucket_server_side_encryption_configuration" "documents" {
  bucket = aws_s3_bucket.documents.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = var.documents_kms_key_arn != "" ? "aws:kms" : "AES256"
      kms_master_key_id = var.documents_kms_key_arn != "" ? var.documents_kms_key_arn : null
    }
    bucket_key_enabled = true
  }
}

# Lifecycle rules for documents bucket
resource "aws_s3_bucket_lifecycle_configuration" "documents" {
  bucket = aws_s3_bucket.documents.id

  rule {
    id     = "manage-document-versions"
    status = "Enabled"

    # Empty filter applies rule to all objects
    filter {}

    # Move old versions to cheaper storage after specified days
    noncurrent_version_transition {
      noncurrent_days = var.documents_transition_days
      storage_class   = "STANDARD_IA"
    }

    # Delete old versions after retention period
    noncurrent_version_expiration {
      noncurrent_days = var.documents_version_retention_days
    }

    # Clean up incomplete multipart uploads
    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }

  # Optional: Move infrequently accessed documents to cheaper storage
  rule {
    id     = "intelligent-tiering"
    status = var.enable_intelligent_tiering ? "Enabled" : "Disabled"

    # Empty filter applies rule to all objects
    filter {}

    transition {
      days          = 90
      storage_class = "INTELLIGENT_TIERING"
    }
  }
}

# Bucket policy for documents - restrict to specific IAM roles
resource "aws_s3_bucket_policy" "documents" {
  count  = length(var.documents_access_role_arns) > 0 ? 1 : 0
  bucket = aws_s3_bucket.documents.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowAuthorizedRoles"
        Effect = "Allow"
        Principal = {
          AWS = var.documents_access_role_arns
        }
        Action = [
          "s3:GetObject",
          "s3:PutObject",
          "s3:DeleteObject",
          "s3:ListBucket",
          "s3:GetObjectVersion",
          "s3:GetObjectTagging",
          "s3:PutObjectTagging"
        ]
        Resource = [
          aws_s3_bucket.documents.arn,
          "${aws_s3_bucket.documents.arn}/*"
        ]
      },
      {
        Sid    = "DenyInsecureTransport"
        Effect = "Deny"
        Principal = "*"
        Action = "s3:*"
        Resource = [
          aws_s3_bucket.documents.arn,
          "${aws_s3_bucket.documents.arn}/*"
        ]
        Condition = {
          Bool = {
            "aws:SecureTransport" = "false"
          }
        }
      }
    ]
  })
}

# Enforce SSL-only access for documents bucket (when no specific roles defined)
resource "aws_s3_bucket_policy" "documents_ssl_only" {
  count  = length(var.documents_access_role_arns) == 0 ? 1 : 0
  bucket = aws_s3_bucket.documents.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "DenyInsecureTransport"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource = [
          aws_s3_bucket.documents.arn,
          "${aws_s3_bucket.documents.arn}/*"
        ]
        Condition = {
          Bool = {
            "aws:SecureTransport" = "false"
          }
        }
      }
    ]
  })
}
