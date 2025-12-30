# CloudFront Module

## Overview

This module creates an **AWS CloudFront** distribution for serving the React frontend application from S3 with:

- **Origin Access Control (OAC)** - Secure S3 access without public bucket
- **SPA Routing** - Redirect 404/403 to index.html for React Router
- **Optimized Caching** - Long TTL for static assets, short for HTML
- **Security Headers** - HSTS, X-Frame-Options, XSS Protection
- **Custom Domain Support** - With ACM certificate and Route 53

---

## Architecture

```
┌─────────────────────────────────────────────────────────────────────────────────────────┐
│                                    Internet                                              │
│                                        │                                                 │
│                                        ▼                                                 │
│    ┌───────────────────────────────────────────────────────────────────────────────┐    │
│    │                         CloudFront Distribution                                │    │
│    │                                                                                │    │
│    │   ┌────────────────────────────────────────────────────────────────────────┐  │    │
│    │   │                        Edge Locations                                   │  │    │
│    │   │                                                                         │  │    │
│    │   │   Users → CDN Edge → Cache Hit? ──Yes──► Return Cached Response        │  │    │
│    │   │                           │                                             │  │    │
│    │   │                          No                                             │  │    │
│    │   │                           │                                             │  │    │
│    │   │                           ▼                                             │  │    │
│    │   │                    Fetch from Origin                                    │  │    │
│    │   │                           │                                             │  │    │
│    │   └───────────────────────────┼─────────────────────────────────────────────┘  │    │
│    │                               │                                                │    │
│    │   ┌───────────────────────────┼─────────────────────────────────────────────┐  │    │
│    │   │                Origin Access Control (OAC)                              │  │    │
│    │   │                                                                         │  │    │
│    │   │   • Signs requests with SigV4                                          │  │    │
│    │   │   • No public bucket access needed                                     │  │    │
│    │   │   • Secure S3 access                                                   │  │    │
│    │   └───────────────────────────┼─────────────────────────────────────────────┘  │    │
│    │                               │                                                │    │
│    └───────────────────────────────┼────────────────────────────────────────────────┘    │
│                                    │                                                     │
│                                    ▼                                                     │
│    ┌───────────────────────────────────────────────────────────────────────────────┐    │
│    │                            S3 Bucket                                           │    │
│    │                                                                                │    │
│    │   ├── index.html         (TTL: 0, always fresh)                               │    │
│    │   ├── static/                                                                  │    │
│    │   │   ├── js/main.abc123.js    (TTL: 1 year, immutable)                       │    │
│    │   │   └── css/styles.def456.css (TTL: 1 year, immutable)                      │    │
│    │   └── assets/                                                                  │    │
│    │       └── images/logo.png      (TTL: 1 week)                                  │    │
│    │                                                                                │    │
│    └───────────────────────────────────────────────────────────────────────────────┘    │
│                                                                                          │
└─────────────────────────────────────────────────────────────────────────────────────────┘
```

---

## SPA Routing

React applications use client-side routing. When a user navigates to `/dashboard/contracts`, there's no actual file at that path in S3.

**The Problem:**
```
User visits: https://app.example.com/dashboard/contracts
S3 returns: 404 (file not found)
```

**The Solution:**
CloudFront custom error responses redirect 403/404 to `index.html`:

```
User visits: https://app.example.com/dashboard/contracts
S3 returns: 404
CloudFront: Returns /index.html with 200 status
React Router: Handles /dashboard/contracts route
```

---

## Usage

### Basic Usage (Dev - No Custom Domain)

```hcl
module "cloudfront" {
  source = "../../modules/cloudfront"

  environment  = "dev"
  project_name = "clientvault"

  # S3 Origin
  s3_bucket_name                 = module.s3.frontend_bucket_name
  s3_bucket_regional_domain_name = module.s3.frontend_bucket_regional_domain_name
  s3_bucket_arn                  = module.s3.frontend_bucket_arn

  # Use CloudFront domain (no custom domain for dev)
  domain_name         = ""
  acm_certificate_arn = ""

  # Cost-effective settings for dev
  price_class = "PriceClass_100"  # North America & Europe only

  # Security headers
  create_security_headers_policy = true
  cors_allowed_origins           = ["*"]

  tags = local.common_tags
}

# Apply the bucket policy to S3
resource "aws_s3_bucket_policy" "frontend" {
  bucket = module.s3.frontend_bucket_id
  policy = module.cloudfront.s3_bucket_policy_json
}
```

### Production Usage (Custom Domain)

```hcl
module "cloudfront" {
  source = "../../modules/cloudfront"

  environment  = "prod"
  project_name = "clientvault"

  # S3 Origin
  s3_bucket_name                 = module.s3.frontend_bucket_name
  s3_bucket_regional_domain_name = module.s3.frontend_bucket_regional_domain_name
  s3_bucket_arn                  = module.s3.frontend_bucket_arn

  # Custom Domain
  domain_name         = "app.clientvault.com"
  acm_certificate_arn = aws_acm_certificate.frontend.arn

  # Route 53
  create_route53_record = true
  route53_zone_id       = aws_route53_zone.main.zone_id

  # Global edge locations for production
  price_class = "PriceClass_All"

  # Origin Shield for better cache hit ratio
  enable_origin_shield   = true
  origin_shield_region   = "us-east-1"

  # Security
  create_security_headers_policy = true
  cors_allowed_origins           = ["https://app.clientvault.com", "https://api.clientvault.com"]
  content_security_policy        = "default-src 'self'; script-src 'self' 'unsafe-inline' https://js.stripe.com; frame-src https://js.stripe.com"

  # Logging
  enable_logging = true
  logging_bucket = "clientvault-logs.s3.amazonaws.com"

  tags = local.common_tags
}
```

---

## Cache Behaviors

| Path Pattern | TTL | Use Case |
|--------------|-----|----------|
| Default (`*`) | Managed policy | HTML files, dynamic content |
| `/static/*` | 1 year | React build output (hashed filenames) |
| `/assets/*` | 1 week | Images, fonts, icons |

### Why Long TTL for /static/*?

React's build process creates files with content hashes:
```
/static/js/main.abc123.js
/static/css/styles.def456.css
```

When content changes, the hash changes, creating a new URL. The old URL is never requested again, so a 1-year TTL is safe.

---

## Security Headers

The module adds these security headers:

| Header | Value | Purpose |
|--------|-------|---------|
| `Strict-Transport-Security` | `max-age=31536000; includeSubDomains; preload` | Force HTTPS |
| `X-Content-Type-Options` | `nosniff` | Prevent MIME sniffing |
| `X-Frame-Options` | `DENY` | Prevent clickjacking |
| `X-XSS-Protection` | `1; mode=block` | XSS filtering |
| `Referrer-Policy` | `strict-origin-when-cross-origin` | Control referrer info |
| `Content-Security-Policy` | Configurable | Control resource loading |

---

## Variables Reference

### Required

| Variable | Type | Description |
|----------|------|-------------|
| `environment` | string | Environment name |
| `project_name` | string | Project name |
| `s3_bucket_name` | string | S3 bucket name |
| `s3_bucket_regional_domain_name` | string | S3 bucket regional domain |
| `s3_bucket_arn` | string | S3 bucket ARN |

### Domain & SSL

| Variable | Type | Default | Description |
|----------|------|---------|-------------|
| `domain_name` | string | `""` | Custom domain name |
| `acm_certificate_arn` | string | `""` | ACM certificate ARN |
| `create_route53_record` | bool | `false` | Create DNS record |
| `route53_zone_id` | string | `""` | Route 53 zone ID |

### Caching

| Variable | Type | Default | Description |
|----------|------|---------|-------------|
| `price_class` | string | `"PriceClass_100"` | Edge location coverage |
| `enable_static_asset_caching` | bool | `true` | Optimize /static/* caching |
| `enable_origin_shield` | bool | `false` | Additional caching layer |

### Security

| Variable | Type | Default | Description |
|----------|------|---------|-------------|
| `viewer_protocol_policy` | string | `"redirect-to-https"` | HTTPS enforcement |
| `create_security_headers_policy` | bool | `true` | Add security headers |
| `cors_allowed_origins` | list(string) | `["*"]` | CORS origins |
| `geo_restriction_type` | string | `"none"` | Geo blocking |

---

## Outputs Reference

| Output | Description |
|--------|-------------|
| `distribution_id` | CloudFront distribution ID |
| `distribution_domain_name` | CloudFront domain (d123.cloudfront.net) |
| `cloudfront_url` | Full HTTPS URL |
| `frontend_url` | Custom domain URL or CloudFront URL |
| `s3_bucket_policy_json` | Policy to apply to S3 bucket |
| `invalidation_command` | CLI command to invalidate cache |

---

## Deploying Frontend Updates

### 1. Build React App
```bash
cd frontend
npm run build
```

### 2. Upload to S3
```bash
aws s3 sync build/ s3://clientvault-dev-frontend --delete
```

### 3. Invalidate Cache
```bash
aws cloudfront create-invalidation \
  --distribution-id E1234567890ABC \
  --paths "/index.html" "/manifest.json"
```

Or invalidate everything:
```bash
aws cloudfront create-invalidation \
  --distribution-id E1234567890ABC \
  --paths "/*"
```

### GitHub Actions Example

```yaml
name: Deploy Frontend

on:
  push:
    branches: [main]
    paths: ['frontend/**']

jobs:
  deploy:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4

      - name: Setup Node.js
        uses: actions/setup-node@v4
        with:
          node-version: '20'
          cache: 'npm'
          cache-dependency-path: frontend/package-lock.json

      - name: Install & Build
        working-directory: frontend
        run: |
          npm ci
          npm run build

      - name: Configure AWS
        uses: aws-actions/configure-aws-credentials@v4
        with:
          aws-access-key-id: ${{ secrets.AWS_ACCESS_KEY_ID }}
          aws-secret-access-key: ${{ secrets.AWS_SECRET_ACCESS_KEY }}
          aws-region: us-east-1

      - name: Deploy to S3
        run: aws s3 sync frontend/build/ s3://${{ vars.FRONTEND_BUCKET }} --delete

      - name: Invalidate CloudFront
        run: |
          aws cloudfront create-invalidation \
            --distribution-id ${{ vars.CLOUDFRONT_DISTRIBUTION_ID }} \
            --paths "/index.html" "/manifest.json"
```

---

## Cost Estimation

### Dev Environment (PriceClass_100)

| Component | Estimate |
|-----------|----------|
| Data transfer (10 GB/month) | $0.85 |
| Requests (100K/month) | $0.01 |
| **Total** | **~$1/month** |

### Production (PriceClass_All)

| Component | Estimate |
|-----------|----------|
| Data transfer (100 GB/month) | $8.50 |
| Requests (1M/month) | $0.10 |
| Origin Shield | $0.0090/10K requests |
| **Total** | **~$10-15/month** |

---

## Troubleshooting

### 403 Forbidden

1. **Check S3 Bucket Policy:**
   ```bash
   aws s3api get-bucket-policy --bucket YOUR_BUCKET
   ```
   Ensure CloudFront is allowed.

2. **Verify OAC is attached:**
   ```bash
   aws cloudfront get-distribution --id YOUR_DIST_ID \
     --query 'Distribution.DistributionConfig.Origins.Items[0].OriginAccessControlId'
   ```

### Content Not Updating

1. **Invalidate cache:**
   ```bash
   aws cloudfront create-invalidation --distribution-id YOUR_DIST_ID --paths "/*"
   ```

2. **Check TTL settings:** HTML should have short TTL.

### CORS Errors

1. **Check response headers policy** includes correct origins
2. **Verify S3 CORS configuration** matches
3. **Check browser console** for specific CORS error

---

## Best Practices Implemented

1. ✅ **Origin Access Control** - Modern, secure S3 access
2. ✅ **SPA Routing** - 403/404 redirect to index.html
3. ✅ **Static Asset Caching** - Long TTL for hashed files
4. ✅ **HTTPS Enforcement** - Redirect HTTP to HTTPS
5. ✅ **Security Headers** - HSTS, X-Frame-Options, etc.
6. ✅ **IPv6 Support** - Enabled for modern clients
7. ✅ **HTTP/2 & HTTP/3** - Latest protocols enabled
8. ✅ **Compression** - Automatic gzip/brotli
9. ✅ **Optional Origin Shield** - Reduce origin load
10. ✅ **Modular Design** - Easy to customize per environment
