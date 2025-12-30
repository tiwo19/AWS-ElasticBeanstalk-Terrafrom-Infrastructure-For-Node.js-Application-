#--------------------------------------------------------------
# S3 Frontend Module - Outputs
#--------------------------------------------------------------

#--------------------------------------------------------------
# Frontend Bucket Outputs
#--------------------------------------------------------------

output "frontend_bucket_id" {
  description = "ID of the frontend S3 bucket"
  value       = aws_s3_bucket.frontend.id
}

output "frontend_bucket_arn" {
  description = "ARN of the frontend S3 bucket"
  value       = aws_s3_bucket.frontend.arn
}

output "frontend_bucket_name" {
  description = "Name of the frontend S3 bucket"
  value       = aws_s3_bucket.frontend.bucket
}

output "frontend_bucket_regional_domain_name" {
  description = "Regional domain name of the frontend bucket"
  value       = aws_s3_bucket.frontend.bucket_regional_domain_name
}

output "frontend_bucket_domain_name" {
  description = "Domain name of the frontend bucket"
  value       = aws_s3_bucket.frontend.bucket_domain_name
}

output "frontend_website_endpoint" {
  description = "Website endpoint of the frontend bucket"
  value       = aws_s3_bucket_website_configuration.frontend.website_endpoint
}

output "frontend_website_domain" {
  description = "Website domain of the frontend bucket"
  value       = aws_s3_bucket_website_configuration.frontend.website_domain
}

#--------------------------------------------------------------
# Documents Bucket Outputs
#--------------------------------------------------------------

output "documents_bucket_id" {
  description = "ID of the documents S3 bucket"
  value       = aws_s3_bucket.documents.id
}

output "documents_bucket_arn" {
  description = "ARN of the documents S3 bucket"
  value       = aws_s3_bucket.documents.arn
}

output "documents_bucket_name" {
  description = "Name of the documents S3 bucket"
  value       = aws_s3_bucket.documents.bucket
}

output "documents_bucket_regional_domain_name" {
  description = "Regional domain name of the documents bucket"
  value       = aws_s3_bucket.documents.bucket_regional_domain_name
}

#--------------------------------------------------------------
# Combined Outputs (for IAM module integration)
#--------------------------------------------------------------

output "all_bucket_arns" {
  description = "List of all bucket ARNs created by this module"
  value = [
    aws_s3_bucket.frontend.arn,
    aws_s3_bucket.documents.arn
  ]
}
