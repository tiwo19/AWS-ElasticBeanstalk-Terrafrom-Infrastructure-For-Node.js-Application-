# Elastic Beanstalk Environment Module

## Overview

This module creates an **AWS Elastic Beanstalk** application and environment for deploying the Node.js backend. Elastic Beanstalk is a Platform-as-a-Service (PaaS) that handles:

- EC2 instance provisioning and management
- Application Load Balancer configuration
- Auto Scaling based on CPU/traffic
- Health monitoring and automatic recovery
- Zero-downtime deployments
- Platform updates and patching

**Per ADR-002:** We chose Elastic Beanstalk for its managed infrastructure, built-in scaling, and lower operational overhead compared to raw EC2 or ECS.

---

## Architecture

```
┌─────────────────────────────────────────────────────────────────────────────────────────┐
│                            Elastic Beanstalk Environment                                 │
│                                                                                          │
│    ┌─────────────────────────────────────────────────────────────────────────────────┐  │
│    │                              Public Subnets                                      │  │
│    │                                                                                  │  │
│    │    ┌──────────────────────────────────────────────────────────────────────┐     │  │
│    │    │              Application Load Balancer (ALB)                          │     │  │
│    │    │                                                                       │     │  │
│    │    │   ┌─────────────────┐              ┌─────────────────┐               │     │  │
│    │    │   │  Listener :80   │              │  Listener :443  │               │     │  │
│    │    │   │  (HTTP)         │──────────────│  (HTTPS + ACM)  │               │     │  │
│    │    │   └─────────────────┘   Redirect   └─────────────────┘               │     │  │
│    │    │                                            │                          │     │  │
│    │    └────────────────────────────────────────────┼──────────────────────────┘     │  │
│    └─────────────────────────────────────────────────┼────────────────────────────────┘  │
│                                                      │                                   │
│                                                      ▼                                   │
│    ┌─────────────────────────────────────────────────────────────────────────────────┐  │
│    │                              Private Subnets                                     │  │
│    │                                                                                  │  │
│    │    ┌───────────────────────────────────────────────────────────────────────┐    │  │
│    │    │                    Auto Scaling Group                                  │    │  │
│    │    │                                                                        │    │  │
│    │    │  ┌─────────────────────┐  ┌─────────────────────┐  ┌────────────────┐ │    │  │
│    │    │  │   EC2 Instance      │  │   EC2 Instance      │  │  EC2 Instance  │ │    │  │
│    │    │  │   (t3.medium)       │  │   (t3.medium)       │  │  (t3.medium)   │ │    │  │
│    │    │  │                     │  │                     │  │                │ │    │  │
│    │    │  │   Node.js 20        │  │   Node.js 20        │  │  Node.js 20    │ │    │  │
│    │    │  │   Amazon Linux 2023 │  │   Amazon Linux 2023 │  │  AL 2023       │ │    │  │
│    │    │  │                     │  │                     │  │                │ │    │  │
│    │    │  │   App Port: 8080    │  │   App Port: 8080    │  │  Port: 8080    │ │    │  │
│    │    │  └─────────────────────┘  └─────────────────────┘  └────────────────┘ │    │  │
│    │    │                                                                        │    │  │
│    │    │  Min: 1    Max: 4    Scale on: CPU > 70%                              │    │  │
│    │    └───────────────────────────────────────────────────────────────────────┘    │  │
│    └─────────────────────────────────────────────────────────────────────────────────┘  │
│                                                                                          │
│    Environment Variables:                                                                │
│    ├── NODE_ENV=production                                                              │
│    ├── DATABASE_HOST=xxx.rds.amazonaws.com                                              │
│    ├── DATABASE_PORT=5432                                                               │
│    ├── AWS_S3_BUCKET=clientvault-dev-documents                                          │
│    ├── SESSION_SECRET=***                                                               │
│    └── ... (from SSM at runtime)                                                        │
│                                                                                          │
└─────────────────────────────────────────────────────────────────────────────────────────┘
```

---

## What This Module Creates

### Core Resources

| Resource | Purpose |
|----------|---------|
| `aws_elastic_beanstalk_application` | Application container (one per project) |
| `aws_elastic_beanstalk_environment` | Environment (one per stage: dev, staging, prod) |

### Optional Resources

| Resource | Purpose | Created When |
|----------|---------|--------------|
| `aws_s3_bucket.app_versions` | Store application ZIP files | `create_app_version_bucket = true` |

---

## Deployment Strategy (Per ADR-003)

This module implements **Rolling Deployments** as specified in the Architecture Decision Records:

```
Rolling Deployment Process:
┌─────────────────────────────────────────────────────────────────────┐
│  1. Start: All instances running v1.0                               │
│                                                                     │
│     ┌────────┐  ┌────────┐  ┌────────┐  ┌────────┐                 │
│     │ v1.0 ✓ │  │ v1.0 ✓ │  │ v1.0 ✓ │  │ v1.0 ✓ │                 │
│     └────────┘  └────────┘  └────────┘  └────────┘                 │
├─────────────────────────────────────────────────────────────────────┤
│  2. Batch 1: Take 50% out of service, deploy v2.0                   │
│                                                                     │
│     ┌────────┐  ┌────────┐  ┌────────┐  ┌────────┐                 │
│     │ v2.0 ↻ │  │ v2.0 ↻ │  │ v1.0 ✓ │  │ v1.0 ✓ │                 │
│     └────────┘  └────────┘  └────────┘  └────────┘                 │
│     Deploying... Deploying..  Still serving traffic                │
├─────────────────────────────────────────────────────────────────────┤
│  3. Batch 1 healthy, move to Batch 2                                │
│                                                                     │
│     ┌────────┐  ┌────────┐  ┌────────┐  ┌────────┐                 │
│     │ v2.0 ✓ │  │ v2.0 ✓ │  │ v2.0 ↻ │  │ v2.0 ↻ │                 │
│     └────────┘  └────────┘  └────────┘  └────────┘                 │
│     Serving traffic         Deploying... Deploying...              │
├─────────────────────────────────────────────────────────────────────┤
│  4. Complete: All instances running v2.0                            │
│                                                                     │
│     ┌────────┐  ┌────────┐  ┌────────┐  ┌────────┐                 │
│     │ v2.0 ✓ │  │ v2.0 ✓ │  │ v2.0 ✓ │  │ v2.0 ✓ │                 │
│     └────────┘  └────────┘  └────────┘  └────────┘                 │
└─────────────────────────────────────────────────────────────────────┘

✓ = Healthy, serving traffic
↻ = Deploying, temporarily out of load balancer
```

**Why Rolling?** (Per ADR-003)
- Simpler operational model
- Lower cost (no duplicate environment)
- Suitable for early-stage traffic levels
- Brief mixed-version window is acceptable

---

## Usage

### Basic Usage (Dev Environment)

```hcl
module "eb" {
  source = "../../modules/eb-environment"

  environment  = "dev"
  project_name = "clientvault"
  aws_region   = "us-east-1"

  # VPC Configuration
  vpc_id             = module.vpc.vpc_id
  private_subnet_ids = module.vpc.private_subnet_ids
  public_subnet_ids  = module.vpc.public_subnet_ids

  # Security Groups
  app_security_group_id = module.vpc.application_security_group_id
  alb_security_group_id = module.vpc.alb_security_group_id

  # IAM Configuration
  instance_profile_name = module.iam.eb_instance_profile_name
  eb_service_role_arn   = module.iam.eb_service_role_arn

  # Instance Configuration
  instance_type = "t3.medium"
  min_instances = 1
  max_instances = 2

  # Database Configuration
  database_host     = module.rds.db_address
  database_port     = module.rds.db_port
  database_name     = module.rds.db_name
  database_username = "dbadmin"

  # S3 Configuration
  s3_documents_bucket = module.s3.documents_bucket_name
  s3_frontend_bucket  = module.s3.frontend_bucket_name

  # Additional Environment Variables
  environment_variables = {
    SESSION_SECRET = "your-session-secret-here"
  }

  # SSM Paths (app reads secrets at runtime)
  ssm_parameter_paths = {
    DATABASE_PASSWORD_SSM_PATH = module.rds.ssm_parameter_password_path
  }

  tags = {
    Project     = "ClientVault"
    Environment = "dev"
  }
}
```

### Production Usage (with HTTPS)

```hcl
module "eb" {
  source = "../../modules/eb-environment"

  environment  = "prod"
  project_name = "clientvault"
  aws_region   = "us-east-1"

  # VPC
  vpc_id             = module.vpc.vpc_id
  private_subnet_ids = module.vpc.private_subnet_ids
  public_subnet_ids  = module.vpc.public_subnet_ids

  # Security
  app_security_group_id = module.vpc.application_security_group_id
  alb_security_group_id = module.vpc.alb_security_group_id

  # IAM
  instance_profile_name = module.iam.eb_instance_profile_name
  eb_service_role_arn   = module.iam.eb_service_role_arn

  # Scaling (Production)
  instance_type = "t3.large"
  min_instances = 2
  max_instances = 8

  # HTTPS Configuration
  enable_https           = true
  ssl_certificate_arn    = "arn:aws:acm:us-east-1:123456789:certificate/xxx"
  redirect_http_to_https = true

  # Session Stickiness (for session-based auth)
  stickiness_enabled  = true
  stickiness_duration = 86400  # 24 hours

  # Database
  database_host     = module.rds.db_address
  database_port     = module.rds.db_port
  database_name     = module.rds.db_name
  database_username = "dbadmin"

  # Deployment (Rolling per ADR-003)
  deployment_policy = "Rolling"
  batch_size_type   = "Percentage"
  batch_size        = 25  # 25% at a time for production

  # Monitoring
  enhanced_health_reporting = true
  stream_logs               = true
  log_retention_days        = 90

  tags = {
    Project     = "ClientVault"
    Environment = "prod"
  }
}
```

---

## Environment Variables

This module sets the following environment variables on EC2 instances:

### Automatically Set

| Variable | Source | Description |
|----------|--------|-------------|
| `NODE_ENV` | `var.node_env` | Always "production" for deployed environments |
| `AWS_REGION` | `var.aws_region` | AWS region |
| `AWS_S3_BUCKET` | `var.s3_documents_bucket` | Documents S3 bucket |
| `AWS_S3_FRONTEND_BUCKET` | `var.s3_frontend_bucket` | Frontend S3 bucket |
| `PORT` | `var.app_port` | App port (8080) |
| `DATABASE_HOST` | `var.database_host` | RDS hostname |
| `DATABASE_PORT` | `var.database_port` | RDS port (5432) |
| `DATABASE_NAME` | `var.database_name` | Database name |
| `DATABASE_USERNAME` | `var.database_username` | DB username |

### User-Provided (via `environment_variables`)

```hcl
environment_variables = {
  SESSION_SECRET        = "your-secret-here"
  OPENAI_API_KEY        = "sk-..."
  STRIPE_SECRET_KEY     = "sk_live_..."
  STRIPE_WEBHOOK_SECRET = "whsec_..."
}
```

### SSM-Based Secrets (Recommended for Sensitive Values)

Instead of putting secrets in environment variables (visible in EB console), reference SSM paths:

```hcl
ssm_parameter_paths = {
  DATABASE_PASSWORD_SSM_PATH    = "/dev/database/password"
  SESSION_SECRET_SSM_PATH       = "/dev/app/session_secret"
  OPENAI_API_KEY_SSM_PATH       = "/dev/app/openai_api_key"
  STRIPE_SECRET_KEY_SSM_PATH    = "/dev/app/stripe_secret_key"
}
```

Your Node.js app reads these at runtime:

```javascript
const { SSMClient, GetParameterCommand } = require('@aws-sdk/client-ssm');

async function getSecret(path) {
  const ssm = new SSMClient({ region: process.env.AWS_REGION });
  const response = await ssm.send(new GetParameterCommand({
    Name: path,
    WithDecryption: true
  }));
  return response.Parameter.Value;
}

// Usage
const dbPassword = await getSecret(process.env.DATABASE_PASSWORD_SSM_PATH);
```

---

## Variables Reference

### Required Variables

| Variable | Type | Description |
|----------|------|-------------|
| `environment` | string | Environment name (dev, staging, prod) |
| `vpc_id` | string | VPC ID |
| `private_subnet_ids` | list(string) | Subnets for EC2 instances |
| `public_subnet_ids` | list(string) | Subnets for ALB |
| `app_security_group_id` | string | Security group for EC2 |
| `alb_security_group_id` | string | Security group for ALB |
| `instance_profile_name` | string | IAM instance profile |
| `eb_service_role_arn` | string | EB service role ARN |

### Instance Configuration

| Variable | Type | Default | Description |
|----------|------|---------|-------------|
| `instance_type` | string | `"t3.medium"` | EC2 instance type |
| `min_instances` | number | `1` | Minimum instances |
| `max_instances` | number | `4` | Maximum instances |
| `root_volume_size` | number | `20` | Root volume GB |

### Load Balancer

| Variable | Type | Default | Description |
|----------|------|---------|-------------|
| `enable_https` | bool | `false` | Enable HTTPS listener |
| `ssl_certificate_arn` | string | `""` | ACM certificate ARN |
| `stickiness_enabled` | bool | `true` | Enable session stickiness |
| `stickiness_duration` | number | `86400` | Cookie duration (seconds) |

### Health Check

| Variable | Type | Default | Description |
|----------|------|---------|-------------|
| `health_check_path` | string | `"/api/health"` | Health check endpoint |
| `health_check_interval` | number | `15` | Check interval (seconds) |
| `healthy_threshold` | number | `3` | Healthy check count |
| `unhealthy_threshold` | number | `5` | Unhealthy check count |

### Deployment

| Variable | Type | Default | Description |
|----------|------|---------|-------------|
| `deployment_policy` | string | `"Rolling"` | Deployment strategy |
| `batch_size_type` | string | `"Percentage"` | Batch type |
| `batch_size` | number | `50` | Batch size (%) |

---

## Outputs Reference

| Output | Description |
|--------|-------------|
| `application_name` | EB application name |
| `environment_name` | EB environment name |
| `environment_cname` | Environment CNAME (URL) |
| `environment_endpoint_url` | Endpoint URL |
| `load_balancer_url` | HTTP URL |
| `load_balancer_url_https` | HTTPS URL |
| `autoscaling_groups` | ASG names |
| `deployment_info` | Deployment configuration summary |

---

## Health Check Endpoint

Your Node.js app should implement a health check endpoint:

```javascript
// routes/health.js
app.get('/api/health', async (req, res) => {
  try {
    // Check database connectivity
    await db.query('SELECT 1');
    
    res.status(200).json({
      status: 'healthy',
      timestamp: new Date().toISOString(),
      version: process.env.npm_package_version,
      environment: process.env.NODE_ENV
    });
  } catch (error) {
    res.status(503).json({
      status: 'unhealthy',
      error: error.message
    });
  }
});
```

---

## Deploying Your Application

### Using EB CLI

```bash
# Install EB CLI
pip install awsebcli

# Initialize (first time only)
cd /path/to/your/app
eb init clientvault-app --region us-east-1 --platform "Node.js 20"

# Deploy
eb deploy clientvault-dev

# Check status
eb status

# View logs
eb logs
```

### Using AWS CLI

```bash
# Create application version
aws elasticbeanstalk create-application-version \
  --application-name clientvault-app \
  --version-label v1.0.0 \
  --source-bundle S3Bucket=my-bucket,S3Key=app-v1.0.0.zip

# Update environment
aws elasticbeanstalk update-environment \
  --environment-name clientvault-dev \
  --version-label v1.0.0
```

### Using GitHub Actions

```yaml
name: Deploy to Elastic Beanstalk

on:
  push:
    branches: [main]

jobs:
  deploy:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      
      - name: Generate deployment package
        run: zip -r deploy.zip . -x "*.git*"
      
      - name: Deploy to EB
        uses: einaregilsson/beanstalk-deploy@v21
        with:
          aws_access_key: ${{ secrets.AWS_ACCESS_KEY_ID }}
          aws_secret_key: ${{ secrets.AWS_SECRET_ACCESS_KEY }}
          application_name: clientvault-app
          environment_name: clientvault-dev
          region: us-east-1
          version_label: ${{ github.sha }}
          deployment_package: deploy.zip
```

---

## Cost Estimation

### Dev Environment

| Component | Cost/Month |
|-----------|------------|
| 1x t3.medium EC2 | $30 |
| ALB | $16 + data |
| CloudWatch Logs | ~$3 |
| **Total** | **~$50** |

### Production Environment

| Component | Cost/Month |
|-----------|------------|
| 2-4x t3.large EC2 | $120-240 |
| ALB | $16 + data |
| CloudWatch Logs | ~$10 |
| **Total** | **~$150-270** |

---

## Troubleshooting

### Environment Health: Red/Severe

1. **Check Health Dashboard:** EB Console → Environment → Health
2. **View Logs:** `eb logs` or CloudWatch Logs
3. **Common Issues:**
   - App not starting (check `npm start` command)
   - Health check failing (verify `/api/health` endpoint)
   - Database connection issues (check security groups)

### Deployment Stuck

```bash
# Cancel deployment
aws elasticbeanstalk abort-environment-update \
  --environment-name clientvault-dev

# Or use EB CLI
eb abort
```

### Instance Not Receiving Traffic

1. Check security group rules (ALB → App)
2. Verify health check is passing
3. Check target group in EC2 console

### App Not Starting

Check `/var/log/web.stdout.log` on the instance:

```bash
# SSH to instance (if enabled)
eb ssh

# View logs
cat /var/log/web.stdout.log
cat /var/log/eb-engine.log
```

---

## Best Practices Implemented

1. ✅ **Private Subnets** - EC2 instances not directly exposed
2. ✅ **ALB in Public Subnets** - Only load balancer is internet-facing
3. ✅ **Rolling Deployment** - Zero-downtime deployments
4. ✅ **Enhanced Health Reporting** - Detailed health metrics
5. ✅ **CloudWatch Logs Integration** - Centralized logging
6. ✅ **Session Stickiness** - For session-based authentication
7. ✅ **Auto Scaling** - Automatic scaling based on CPU
8. ✅ **Managed Updates** - Automatic platform patching
9. ✅ **Environment Variables** - Configuration separated from code
10. ✅ **SSM Integration** - Secure secrets management
