# S3 Frontend Module

## Overview

This module creates **Amazon S3 buckets** for your application:

1. **Frontend Bucket** - Hosts your React static assets (HTML, JS, CSS, images)
2. **Documents Bucket** - Stores user-uploaded documents and evidence files securely

S3 (Simple Storage Service) is AWS's object storage service. Think of it as an infinitely scalable hard drive in the cloud that can also serve websites.

---

## Architecture

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                              S3 Frontend Module                              │
│                                                                              │
│  ┌───────────────────────────────────┐  ┌───────────────────────────────┐   │
│  │      Frontend Bucket              │  │     Documents Bucket          │   │
│  │      (Static Website)             │  │     (Secure Storage)          │   │
│  │                                   │  │                               │   │
│  │  ┌─────────────────────────────┐  │  │  ┌─────────────────────────┐  │   │
│  │  │  React Build Assets         │  │  │  │  User Documents         │  │   │
│  │  │  • index.html               │  │  │  │  • Contracts            │  │   │
│  │  │  • main.js                  │  │  │  │  • Evidence files       │  │   │
│  │  │  • styles.css               │  │  │  │  • Identity docs        │  │   │
│  │  │  • images/                  │  │  │  │  • Corporate docs       │  │   │
│  │  └─────────────────────────────┘  │  │  └─────────────────────────┘  │   │
│  │                                   │  │                               │   │
│  │  Features:                        │  │  Features:                    │   │
│  │  ✓ Static website hosting         │  │  ✗ No website hosting         │   │
│  │  ✓ Versioning (rollbacks)        │  │  ✓ Versioning (doc history)   │   │
│  │  ✓ Public blocked (use CF)       │  │  ✓ Public blocked (always)    │   │
│  │  ✓ CORS for assets               │  │  ✓ Server-side encryption     │   │
│  │  ✓ Lifecycle cleanup             │  │  ✓ Lifecycle tiering          │   │
│  └───────────────────────────────────┘  └───────────────────────────────┘   │
│                                                                              │
│                  │                                    │                      │
│                  ▼                                    ▼                      │
│  ┌───────────────────────────────┐    ┌─────────────────────────────────┐   │
│  │      CloudFront CDN           │    │    Backend API (Presigned URLs) │   │
│  │      (Public Access)          │    │    (Private Access Only)        │   │
│  └───────────────────────────────┘    └─────────────────────────────────┘   │
└─────────────────────────────────────────────────────────────────────────────┘
```

---

## Why Two Separate Buckets?

| Aspect | Frontend Bucket | Documents Bucket |
|--------|----------------|------------------|
| **Purpose** | Serve website to users | Store sensitive files |
| **Access Pattern** | Public (via CloudFront) | Private (via presigned URLs) |
| **Content Type** | Static, rarely changes | Dynamic, user-generated |
| **Compliance** | Low sensitivity | High sensitivity (PII, legal) |
| **Versioning Need** | Rollback deployments | Document version history |
| **Encryption** | AES-256 (sufficient) | KMS optional (compliance) |

---

## Frontend Bucket Deep Dive

### Static Website Hosting

```hcl
resource "aws_s3_bucket_website_configuration" "frontend" {
  index_document {
    suffix = "index.html"
  }
  error_document {
    key = "index.html"  # SPA fallback
  }
}
```

**Why `error_document = index.html`?**

Your React app uses client-side routing. When a user navigates to `/agreements/123`:

1. Browser requests `/agreements/123` from S3
2. S3 says "File not found!" (404)
3. S3 returns `index.html` instead (because of error_document)
4. React loads, reads the URL, and renders the correct component

Without this, direct links to routes would show 404 errors.

### Versioning Explained

```
s3://frontend-bucket/
├── index.html
│   ├── Version: abc123 (Dec 26, 10:00 AM) ← CURRENT
│   ├── Version: xyz789 (Dec 25, 2:00 PM)  ← Previous
│   └── Version: def456 (Dec 24, 9:00 AM)  ← Older
```

**Benefits:**
- **Rollback:** If a deployment breaks, restore previous version instantly
- **Audit Trail:** See when files changed
- **Accidental Delete Protection:** Deleted files can be recovered

### Public Access Block

```hcl
resource "aws_s3_bucket_public_access_block" "frontend" {
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}
```

**Wait, if it's a website, why block public access?**

We're using **CloudFront** as the entry point, not S3 directly. This gives us:
- HTTPS (S3 website hosting is HTTP only)
- Global CDN caching
- DDoS protection
- Custom domain support

CloudFront has special permission (via OAC) to read from S3 even though public is blocked.

### CORS Configuration

```hcl
cors_rule {
  allowed_headers = ["*"]
  allowed_methods = ["GET", "HEAD"]
  allowed_origins = var.allowed_origins
  expose_headers  = ["ETag", "Content-Length", ...]
  max_age_seconds = 86400
}
```

**What is CORS?**

CORS (Cross-Origin Resource Sharing) controls which websites can load resources from your S3 bucket.

**Example:** Your app at `https://app.example.com` loads a font from `https://bucket.s3.amazonaws.com`. The browser checks:

1. Does the S3 response include `Access-Control-Allow-Origin: https://app.example.com`?
2. If yes, allow. If no, block.

**Why we need it:**
- Fonts (woff2) require CORS
- Some images require CORS
- API responses (if ever served from S3)

### Lifecycle Rules

```hcl
rule {
  id     = "cleanup-old-versions"
  status = "Enabled"

  noncurrent_version_expiration {
    noncurrent_days = 30  # Delete old versions after 30 days
  }

  abort_incomplete_multipart_upload {
    days_after_initiation = 7  # Clean up failed uploads
  }
}
```

**Cost Impact Example:**

| Scenario | Without Lifecycle | With Lifecycle (30 days) |
|----------|-------------------|--------------------------|
| 100 deploys/year | 100 versions stored forever | Max 8-9 versions at any time |
| Storage after 1 year | 50 GB | ~5 GB |
| Monthly cost | $1.15 | $0.12 |

---

## Documents Bucket Deep Dive

### Server-Side Encryption

```hcl
rule {
  apply_server_side_encryption_by_default {
    sse_algorithm     = var.documents_kms_key_arn != "" ? "aws:kms" : "AES256"
    kms_master_key_id = var.documents_kms_key_arn
  }
}
```

**Encryption Options:**

| Type | Key Management | Cost | Use Case |
|------|----------------|------|----------|
| **SSE-S3 (AES-256)** | AWS manages keys | Free | Default, good for most cases |
| **SSE-KMS** | You control keys | ~$1/month + API calls | Compliance, audit requirements |

**What encryption protects:**
- Data at rest (on AWS disks)
- Protects against physical theft of drives
- Protects against unauthorized AWS employee access

**What encryption does NOT protect:**
- Data in transit (use HTTPS)
- Authorized users with IAM permissions

### Intelligent Tiering

```hcl
rule {
  id     = "intelligent-tiering"
  status = var.enable_intelligent_tiering ? "Enabled" : "Disabled"

  transition {
    days          = 90
    storage_class = "INTELLIGENT_TIERING"
  }
}
```

**What is Intelligent Tiering?**

AWS automatically moves objects between access tiers based on usage:

```
Frequent Access ──(30 days no access)──► Infrequent Access
       ▲                                        │
       └────────(object accessed)───────────────┘
```

**Cost Savings:**
- Frequently accessed: $0.023/GB
- Infrequently accessed: $0.0125/GB (46% cheaper)
- Archive: $0.004/GB (83% cheaper)

### SSL-Only Policy

```hcl
{
  "Sid": "DenyInsecureTransport",
  "Effect": "Deny",
  "Principal": "*",
  "Action": "s3:*",
  "Condition": {
    "Bool": {
      "aws:SecureTransport": "false"
    }
  }
}
```

This **denies** any request that doesn't use HTTPS. Prevents accidental HTTP access that could expose sensitive documents.

---

## Usage

### Basic Usage

```hcl
module "s3" {
  source = "../../modules/s3-frontend"

  environment  = "dev"
  project_name = "clientvault"

  tags = {
    Project = "ClientVault"
  }
}
```

### With CloudFront Integration

```hcl
module "s3" {
  source = "../../modules/s3-frontend"

  environment  = "prod"
  project_name = "clientvault"

  # CloudFront will be given access to the bucket
  cloudfront_distribution_arn = module.cloudfront.distribution_arn

  # Restrict CORS to your domains
  allowed_origins = [
    "https://app.clientvault.com",
    "https://www.clientvault.com"
  ]

  tags = {
    Project = "ClientVault"
  }
}
```

### With KMS Encryption for Documents

```hcl
module "s3" {
  source = "../../modules/s3-frontend"

  environment  = "prod"
  project_name = "clientvault"

  # Use KMS for document encryption (compliance requirement)
  documents_kms_key_arn = aws_kms_key.documents.arn

  # IAM roles that can access documents
  documents_access_role_arns = [
    module.iam.eb_ec2_role_arn
  ]

  tags = {
    Project = "ClientVault"
  }
}
```

---

## Variables

### General

| Variable | Type | Default | Description |
|----------|------|---------|-------------|
| `environment` | string | required | Environment name (dev, staging, prod) |
| `project_name` | string | `"clientvault"` | Project name for bucket naming |
| `tags` | map(string) | `{}` | Tags for all resources |

### Frontend Bucket

| Variable | Type | Default | Description |
|----------|------|---------|-------------|
| `allowed_origins` | list(string) | `["*"]` | CORS allowed origins |
| `cors_max_age_seconds` | number | `86400` | CORS preflight cache (24h) |
| `frontend_version_retention_days` | number | `30` | Days to keep old versions |
| `cloudfront_distribution_arn` | string | `""` | CloudFront ARN for bucket policy |

### Documents Bucket

| Variable | Type | Default | Description |
|----------|------|---------|-------------|
| `documents_kms_key_arn` | string | `""` | KMS key for encryption (empty = AES-256) |
| `documents_version_retention_days` | number | `365` | Days to keep old versions |
| `documents_transition_days` | number | `30` | Days before moving to cheaper storage |
| `enable_intelligent_tiering` | bool | `false` | Enable auto storage class optimization |
| `documents_access_role_arns` | list(string) | `[]` | IAM roles allowed to access |

---

## Outputs

| Output | Description |
|--------|-------------|
| `frontend_bucket_id` | Frontend bucket ID |
| `frontend_bucket_arn` | Frontend bucket ARN |
| `frontend_bucket_name` | Frontend bucket name |
| `frontend_bucket_regional_domain_name` | Regional domain for CloudFront origin |
| `frontend_website_endpoint` | S3 website endpoint URL |
| `documents_bucket_id` | Documents bucket ID |
| `documents_bucket_arn` | Documents bucket ARN |
| `documents_bucket_name` | Documents bucket name |
| `all_bucket_arns` | List of all bucket ARNs (for IAM module) |

---

## Deploying React App to Frontend Bucket

After running `terraform apply`, deploy your React build:

```bash
# Build your React app
cd client
npm run build

# Sync to S3 (replace with your bucket name)
aws s3 sync dist/ s3://clientvault-dev-frontend \
  --delete \
  --cache-control "max-age=31536000" \
  --exclude "index.html"

# Upload index.html with no-cache (so users always get latest)
aws s3 cp dist/index.html s3://clientvault-dev-frontend/index.html \
  --cache-control "no-cache, no-store, must-revalidate"

# Invalidate CloudFront cache
aws cloudfront create-invalidation \
  --distribution-id YOUR_DIST_ID \
  --paths "/*"
```

---

## Cost Estimation

### Frontend Bucket (Dev)

| Resource | Usage | Monthly Cost |
|----------|-------|--------------|
| Storage | 100 MB | $0.0023 |
| GET Requests | 10,000 | $0.004 |
| **Total** | | **~$0.01** |

### Documents Bucket (Prod)

| Resource | Usage | Monthly Cost |
|----------|-------|--------------|
| Storage | 50 GB | $1.15 |
| GET Requests | 100,000 | $0.04 |
| PUT Requests | 10,000 | $0.05 |
| **Total** | | **~$1.25** |

---

## Security Checklist

- [x] All public access blocked
- [x] Versioning enabled (accidental delete protection)
- [x] Server-side encryption enabled
- [x] HTTPS enforced via bucket policy
- [x] CORS restricted to known origins (in prod)
- [x] CloudFront OAC for frontend access
- [x] IAM role-based access for documents
- [x] Lifecycle rules prevent unbounded growth
