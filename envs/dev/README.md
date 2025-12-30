# Development Environment Configuration

## Overview

This directory contains the Terraform configuration for the **ClientVault Development Environment**. It orchestrates all infrastructure modules to create a complete, working AWS environment for development and testing.

```
┌─────────────────────────────────────────────────────────────────────────────────────────┐
│                         ClientVault Dev Environment Architecture                        │
│                                                                                          │
│    ┌─────────────────────────────────────────────────────────────────────────────────┐  │
│    │                              VPC (10.0.0.0/16)                                   │  │
│    │                                                                                  │  │
│    │   ┌─────────────────────────────────────────────────────────────────────────┐   │  │
│    │   │                         Public Subnets                                   │   │  │
│    │   │   ┌─────────────────┐           ┌─────────────────┐                     │   │  │
│    │   │   │ 10.0.1.0/24     │           │ 10.0.2.0/24     │                     │   │  │
│    │   │   │ (us-east-1a)    │           │ (us-east-1b)    │                     │   │  │
│    │   │   │                 │           │                 │                     │   │  │
│    │   │   │   ┌─────────────┴───────────┴─────────────┐   │                     │   │  │
│    │   │   │   │     Application Load Balancer         │   │                     │   │  │
│    │   │   │   │     (HTTP :80 / HTTPS :443)           │   │                     │   │  │
│    │   │   │   └───────────────────┬───────────────────┘   │                     │   │  │
│    │   │   │                       │                       │                     │   │  │
│    │   │   │   NAT Gateway ────────┼───────────────────────┤                     │   │  │
│    │   │   └───────────────────────┼───────────────────────┘                     │   │  │
│    │   └───────────────────────────┼─────────────────────────────────────────────┘   │  │
│    │                               │                                                  │  │
│    │   ┌───────────────────────────┼─────────────────────────────────────────────┐   │  │
│    │   │                         Private Subnets                                  │   │  │
│    │   │   ┌─────────────────┐     │     ┌─────────────────┐                     │   │  │
│    │   │   │ 10.0.11.0/24    │     │     │ 10.0.12.0/24    │                     │   │  │
│    │   │   │ (us-east-1a)    │     │     │ (us-east-1b)    │                     │   │  │
│    │   │   │                 │     ▼     │                 │                     │   │  │
│    │   │   │   ┌─────────────┴───────────┴─────────────┐   │                     │   │  │
│    │   │   │   │     Elastic Beanstalk Environment     │   │                     │   │  │
│    │   │   │   │     ┌─────────────────────────────┐   │   │                     │   │  │
│    │   │   │   │     │   EC2 (t3.medium)           │   │   │                     │   │  │
│    │   │   │   │     │   Node.js 20 / AL2023       │   │   │                     │   │  │
│    │   │   │   │     │   Port 8080                 │   │   │                     │   │  │
│    │   │   │   │     └─────────────────────────────┘   │   │                     │   │  │
│    │   │   │   └───────────────────┬───────────────────┘   │                     │   │  │
│    │   │   └───────────────────────┼───────────────────────┘                     │   │  │
│    │   └───────────────────────────┼─────────────────────────────────────────────┘   │  │
│    │                               │                                                  │  │
│    │   ┌───────────────────────────┼─────────────────────────────────────────────┐   │  │
│    │   │                         Database Subnets                                 │   │  │
│    │   │   ┌─────────────────┐     │     ┌─────────────────┐                     │   │  │
│    │   │   │ 10.0.21.0/24    │     │     │ 10.0.22.0/24    │                     │   │  │
│    │   │   │ (us-east-1a)    │     ▼     │ (us-east-1b)    │                     │   │  │
│    │   │   │          ┌──────────────────────┐             │                     │   │  │
│    │   │   │          │   RDS PostgreSQL     │             │                     │   │  │
│    │   │   │          │   16.4 (db.t3.medium)│             │                     │   │  │
│    │   │   │          │   Single-AZ          │             │                     │   │  │
│    │   │   │          └──────────────────────┘             │                     │   │  │
│    │   │   └───────────────────────────────────────────────┘                     │   │  │
│    │   └─────────────────────────────────────────────────────────────────────────┘   │  │
│    └─────────────────────────────────────────────────────────────────────────────────┘  │
│                                                                                          │
│    External Services:                                                                    │
│    ┌─────────────────┐  ┌─────────────────┐  ┌─────────────────┐                        │
│    │ S3: Frontend    │  │ S3: Documents   │  │ SSM Parameter   │                        │
│    │ Static Assets   │  │ Secure Storage  │  │ Store (Secrets) │                        │
│    └─────────────────┘  └─────────────────┘  └─────────────────┘                        │
│                                                                                          │
└─────────────────────────────────────────────────────────────────────────────────────────┘
```

---

## Directory Structure

```
envs/dev/
├── main.tf          # All module calls and outputs
├── README.md        # This file
└── .terraform/      # Terraform providers (auto-generated)
```

---

## What This Environment Creates

### Module Breakdown

| Module | Resources Created | Purpose |
|--------|-------------------|---------|
| **VPC** | VPC, 6 Subnets, NAT Gateway, IGW, Route Tables, Security Groups | Network infrastructure |
| **S3** | 2 S3 Buckets (frontend, documents) | Static assets & file storage |
| **IAM** | Roles, Policies, Instance Profile | Permissions for EB & app |
| **RDS** | PostgreSQL instance, SSM Parameters | Database & secrets |
| **EB** | Application, Environment, ALB, ASG | Backend deployment platform |
| **CloudFront** | (Optional) CDN Distribution | Frontend delivery |

### Total Resource Count

| Resource Type | Count |
|---------------|-------|
| VPC Resources | ~20 |
| S3 Buckets | 2 |
| IAM Resources | ~15 |
| RDS Resources | ~8 |
| EB Resources | ~5 |
| **Total** | **~50 resources** |

---

## Prerequisites

### 1. AWS CLI Configured
```bash
aws configure
# Or use environment variables:
export AWS_ACCESS_KEY_ID="your-key"
export AWS_SECRET_ACCESS_KEY="your-secret"
export AWS_REGION="us-east-1"
```

### 2. S3 Backend Bucket
The backend bucket must exist before running Terraform:
```bash
aws s3 mb s3://my-terraform-state-bucket-clientvaulthq --region us-east-1
aws s3api put-bucket-versioning \
  --bucket my-terraform-state-bucket-clientvaulthq \
  --versioning-configuration Status=Enabled
```

### 3. Terraform >= 1.0
```bash
terraform version
# Should be 1.0+
```

---

## Usage

### Initial Setup

```bash
# Navigate to dev environment
cd Infra/envs/dev

# Initialize Terraform (downloads providers, configures backend)
terraform init

# Preview what will be created
terraform plan

# Apply the configuration
terraform apply
```

### Day-to-Day Commands

```bash
# Check current state
terraform show

# See all outputs
terraform output

# See specific output
terraform output eb_environment_url

# See sensitive output
terraform output -json elastic_beanstalk_config | jq

# Plan changes after modifying main.tf
terraform plan

# Apply changes
terraform apply

# Destroy everything (careful!)
terraform destroy
```

---

## Module Configuration Details

### 1. VPC Module

```hcl
module "vpc" {
  source = "../../modules/vpc"

  environment = local.environment      # "dev"
  vpc_cidr    = "10.0.0.0/16"          # 65,536 IP addresses
  az_count    = 2                       # 2 Availability Zones

  # NAT Gateway - Single for dev (cost savings)
  enable_nat_gateway = true
  single_nat_gateway = true             # $32/month savings vs 2 NATs

  app_port          = 8080              # Node.js port
  enable_ssh_access = true              # Allow SSH for debugging
  enable_flow_logs  = false             # Disabled for dev
}
```

**Why These Settings?**
- **Single NAT Gateway:** Dev doesn't need HA for NAT. Saves ~$32/month.
- **2 AZs:** Minimum for ALB. Can expand to 3 for prod.
- **Flow Logs Disabled:** Saves costs. Enable in prod for security auditing.

### 2. S3 Module

```hcl
module "s3" {
  source = "../../modules/s3-frontend"

  environment  = local.environment
  project_name = local.project_name

  allowed_origins = ["*"]               # CORS - restrict in prod!

  frontend_version_retention_days  = 30  # Keep old versions 30 days
  documents_version_retention_days = 90  # Documents kept longer

  cloudfront_distribution_arn = ""      # Add when enabling CloudFront
  documents_access_role_arns  = [module.iam.eb_ec2_role_arn]
  documents_kms_key_arn       = ""      # Use AWS-managed keys for dev
}
```

**Buckets Created:**
| Bucket | Purpose | Features |
|--------|---------|----------|
| `clientvault-dev-frontend` | React build output | Versioning, static hosting |
| `clientvault-dev-documents` | User uploads, contracts | Versioning, encryption, private |

### 3. IAM Module

```hcl
module "iam" {
  source = "../../modules/iam"

  environment    = local.environment
  aws_region     = local.aws_region
  aws_account_id = data.aws_caller_identity.current.account_id

  s3_bucket_arns            = module.s3.all_bucket_arns
  cloudwatch_log_group_arns = []
  ssm_parameter_path_prefix = "/${local.environment}"

  enable_rds_iam_auth = false           # Enable after RDS is created
  rds_resource_id     = ""

  create_eb_worker_role             = true
  create_multicontainer_docker_role = false
}
```

**Roles Created:**
| Role | Purpose |
|------|---------|
| `eb-ec2-role-dev` | Attached to EC2 instances in EB |
| `eb-service-role-dev` | Used by EB service |
| `eb-worker-role-dev` | For background workers (if used) |

### 4. RDS Module

```hcl
module "rds" {
  source = "../../modules/rds-postgres"

  environment  = local.environment
  project_name = local.project_name

  db_subnet_group_name = module.vpc.db_subnet_group_name
  security_group_ids   = [module.vpc.database_security_group_id]

  engine_version  = "16.4"
  instance_class  = "db.t3.medium"      # 2 vCPU, 4 GB RAM
  database_name   = "clientvault"
  master_username = "dbadmin"

  allocated_storage     = 100           # 100 GB
  max_allocated_storage = 200           # Autoscale to 200 GB
  storage_type          = "gp3"         # Latest SSD type

  multi_az                    = false   # Single-AZ for dev
  backup_retention_period     = 7       # 7 days of backups
  performance_insights_enabled = true
  deletion_protection         = false   # Allow deletion in dev
}
```

**Why Single-AZ?**
- Multi-AZ costs ~2x (standby instance)
- Dev doesn't need automatic failover
- Enable in staging/prod

### 5. Elastic Beanstalk Module

```hcl
module "eb" {
  source = "../../modules/eb-environment"

  environment  = local.environment
  project_name = local.project_name
  aws_region   = local.aws_region

  # VPC - from VPC module
  vpc_id             = module.vpc.vpc_id
  private_subnet_ids = module.vpc.private_subnet_ids
  public_subnet_ids  = module.vpc.public_subnet_ids

  # Security Groups - from VPC module
  app_security_group_id = module.vpc.application_security_group_id
  alb_security_group_id = module.vpc.alb_security_group_id

  # IAM - from IAM module
  instance_profile_name = module.iam.eb_instance_profile_name
  eb_service_role_arn   = module.iam.eb_service_role_arn

  # Instance sizing
  instance_type = "t3.medium"
  min_instances = 1
  max_instances = 2

  # Database - from RDS module
  database_host     = module.rds.db_address
  database_port     = module.rds.db_port
  database_name     = module.rds.db_name
  database_username = module.rds.db_username

  # S3 - from S3 module
  s3_documents_bucket = module.s3.documents_bucket_name
  s3_frontend_bucket  = module.s3.frontend_bucket_name

  # Secrets - change these!
  environment_variables = {
    SESSION_SECRET        = "CHANGE-ME-use-a-strong-random-value"
    OPENAI_API_KEY        = "placeholder-set-via-console"
    STRIPE_SECRET_KEY     = "placeholder-set-via-console"
    STRIPE_WEBHOOK_SECRET = "placeholder-set-via-console"
  }

  ssm_parameter_paths = {
    DATABASE_PASSWORD_SSM_PATH = module.rds.ssm_parameter_password_path
  }

  # Rolling deployment (per ADR-003)
  deployment_policy = "Rolling"
  batch_size        = 50
}
```

---

## Data Flow Between Modules

```
┌──────────────────────────────────────────────────────────────────────────────────────┐
│                              Module Dependencies                                      │
│                                                                                       │
│                        ┌──────────────────────┐                                       │
│                        │      locals {}       │                                       │
│                        │  environment = "dev" │                                       │
│                        │  aws_region = "..."  │                                       │
│                        │  project_name = "..."│                                       │
│                        └──────────┬───────────┘                                       │
│                                   │                                                   │
│            ┌──────────────────────┼──────────────────────┐                           │
│            │                      │                      │                           │
│            ▼                      ▼                      ▼                           │
│   ┌────────────────┐    ┌────────────────┐    ┌────────────────┐                    │
│   │   module.vpc   │    │   module.s3    │    │   module.iam   │                    │
│   │                │    │                │    │                │                    │
│   │ Creates:       │    │ Creates:       │    │ Needs:         │                    │
│   │ • VPC          │    │ • frontend     │    │ • s3_bucket_arns│◄─┐                │
│   │ • Subnets      │    │   bucket       │────┤                │  │                │
│   │ • NAT          │    │ • documents    │    │ Creates:       │  │                │
│   │ • SGs          │    │   bucket       │    │ • eb_ec2_role  │  │                │
│   └───────┬────────┘    └────────┬───────┘    │ • instance_    │  │                │
│           │                      │            │   profile      │  │                │
│           │                      │            └───────┬────────┘  │                │
│           │                      │                    │           │                │
│           │   ┌──────────────────┴────────────────────┘           │                │
│           │   │                                                   │                │
│           ▼   ▼                                                   │                │
│   ┌────────────────────────────────────────────────────┐         │                │
│   │                    module.rds                       │         │                │
│   │                                                     │         │                │
│   │ Needs:                                              │         │                │
│   │ • db_subnet_group_name (from vpc)                  │         │                │
│   │ • security_group_ids (from vpc)                    │         │                │
│   │                                                     │         │                │
│   │ Creates:                                            │         │                │
│   │ • RDS instance                                      │         │                │
│   │ • SSM parameters                                    │         │                │
│   └───────────────────────────┬─────────────────────────┘         │                │
│                               │                                   │                │
│   ┌───────────────────────────┴───────────────────────────────────┘                │
│   │                                                                                │
│   ▼                                                                                │
│   ┌────────────────────────────────────────────────────────────────────┐          │
│   │                          module.eb                                  │          │
│   │                                                                     │          │
│   │ Needs (from all other modules):                                    │          │
│   │ • vpc_id, subnet_ids, security_group_ids (from vpc)               │          │
│   │ • instance_profile_name, eb_service_role_arn (from iam)           │          │
│   │ • db_address, db_port, db_name (from rds)                         │          │
│   │ • documents_bucket_name, frontend_bucket_name (from s3)           │          │
│   │                                                                     │          │
│   │ Creates:                                                           │          │
│   │ • EB Application                                                   │          │
│   │ • EB Environment                                                   │          │
│   │ • ALB                                                              │          │
│   │ • ASG                                                              │          │
│   └─────────────────────────────────────────────────────────────────────┘          │
│                                                                                     │
└─────────────────────────────────────────────────────────────────────────────────────┘
```

---

## Outputs Reference

After running `terraform apply`, these outputs are available:

### Quick Reference

```bash
# Get application URL
terraform output eb_environment_url

# Get database connection info
terraform output db_endpoint
terraform output db_address

# Get SSM paths for secrets
terraform output ssm_db_password_path

# Get all EB config (sensitive)
terraform output -json elastic_beanstalk_config | jq
```

### All Outputs

| Output | Description | Example Value |
|--------|-------------|---------------|
| `vpc_id` | VPC identifier | `vpc-0abc123...` |
| `public_subnet_ids` | ALB subnets | `["subnet-...", "subnet-..."]` |
| `private_subnet_ids` | EC2 subnets | `["subnet-...", "subnet-..."]` |
| `alb_security_group_id` | ALB security group | `sg-0abc123...` |
| `app_security_group_id` | App security group | `sg-0def456...` |
| `eb_instance_profile_name` | IAM profile | `eb-instance-profile-dev` |
| `eb_service_role_arn` | Service role | `arn:aws:iam::...:role/eb-service-role-dev` |
| `frontend_bucket_name` | Frontend S3 | `clientvault-dev-frontend` |
| `documents_bucket_name` | Documents S3 | `clientvault-dev-documents` |
| `frontend_website_endpoint` | S3 website URL | `....s3-website-us-east-1.amazonaws.com` |
| `db_endpoint` | RDS endpoint | `clientvault-dev.xxx.us-east-1.rds.amazonaws.com:5432` |
| `db_address` | RDS hostname | `clientvault-dev.xxx.us-east-1.rds.amazonaws.com` |
| `db_port` | RDS port | `5432` |
| `db_name` | Database name | `clientvault` |
| `db_instance_resource_id` | RDS resource ID | `db-XXXXX` |
| `ssm_db_password_path` | Password SSM path | `/dev/database/password` |
| `ssm_db_connection_string_path` | Connection string path | `/dev/database/connection_string` |
| `eb_environment_url` | App URL | `http://clientvault-dev.us-east-1.elasticbeanstalk.com` |
| `eb_environment_cname` | EB CNAME | `clientvault-dev.us-east-1.elasticbeanstalk.com` |
| `eb_application_name` | EB app name | `clientvault-app` |
| `eb_environment_name` | EB env name | `clientvault-dev` |
| `eb_health_check_url` | Health endpoint | `http://..../api/health` |

---

## Environment Variables Set on EB

The Node.js application receives these environment variables:

| Variable | Source | Value |
|----------|--------|-------|
| `NODE_ENV` | Hardcoded | `production` |
| `PORT` | Hardcoded | `8080` |
| `AWS_REGION` | locals | `us-east-1` |
| `DATABASE_HOST` | module.rds | RDS endpoint |
| `DATABASE_PORT` | module.rds | `5432` |
| `DATABASE_NAME` | module.rds | `clientvault` |
| `DATABASE_USERNAME` | module.rds | `dbadmin` |
| `DATABASE_PASSWORD_SSM_PATH` | module.rds | `/dev/database/password` |
| `AWS_S3_BUCKET` | module.s3 | `clientvault-dev-documents` |
| `AWS_S3_FRONTEND_BUCKET` | module.s3 | `clientvault-dev-frontend` |
| `SESSION_SECRET` | User-provided | ⚠️ Change this! |
| `OPENAI_API_KEY` | User-provided | Placeholder |
| `STRIPE_SECRET_KEY` | User-provided | Placeholder |
| `STRIPE_WEBHOOK_SECRET` | User-provided | Placeholder |

---

## Cost Estimation (Dev Environment)

| Resource | Monthly Cost |
|----------|--------------|
| NAT Gateway (1) | $32 |
| RDS db.t3.medium | $60 |
| EC2 t3.medium (1) | $30 |
| ALB | $16 |
| S3 (minimal) | $1 |
| CloudWatch | $5 |
| **Total** | **~$145/month** |

### Cost Optimization Tips

1. **Stop when not in use:** RDS can be stopped for up to 7 days
2. **Use spot instances:** EB supports spot for dev
3. **Delete on weekends:** If not needed 24/7
4. **Single AZ:** Already configured (saves ~$60)

---

## Common Tasks

### Deploy Application Code

```bash
# Using EB CLI
cd /path/to/backend
eb deploy clientvault-dev

# Using AWS CLI
aws elasticbeanstalk update-environment \
  --environment-name clientvault-dev \
  --version-label v1.0.0
```

### Deploy Frontend

```bash
# Build React app
cd frontend
npm run build

# Upload to S3
aws s3 sync build/ s3://clientvault-dev-frontend --delete

# If using CloudFront, invalidate cache
aws cloudfront create-invalidation \
  --distribution-id YOUR_DIST_ID \
  --paths "/*"
```

### Get Database Password

```bash
aws ssm get-parameter \
  --name "/dev/database/password" \
  --with-decryption \
  --query 'Parameter.Value' \
  --output text
```

### Connect to Database

```bash
# Get password
DB_PASSWORD=$(aws ssm get-parameter --name "/dev/database/password" --with-decryption --query 'Parameter.Value' --output text)

# Connect via psql (requires network access)
psql "host=$(terraform output -raw db_address) port=5432 dbname=clientvault user=dbadmin password=$DB_PASSWORD"
```

### SSH to EC2 Instance

```bash
# Get instance ID from EB
aws elasticbeanstalk describe-environment-resources \
  --environment-name clientvault-dev \
  --query 'EnvironmentResources.Instances[0].Id' \
  --output text

# SSH (requires key pair and bastion/VPN)
aws ssm start-session --target i-xxxxx
```

### View Application Logs

```bash
# Using EB CLI
eb logs

# Using AWS CLI
aws logs tail /aws/elasticbeanstalk/clientvault-dev/var/log/web.stdout.log --follow
```

---

## Troubleshooting

### EB Environment Health: Red

1. **Check EB Console:** Environment → Health
2. **View logs:** `eb logs` or CloudWatch
3. **Common causes:**
   - App not starting (check npm start)
   - Health check failing (verify /api/health)
   - Database connection issues
   - Missing environment variables

### Can't Connect to RDS

1. **Check security groups:** App SG → Database SG rule
2. **Verify subnets:** App must be in private subnet
3. **Check credentials:** SSM parameter exists and readable

### Terraform Apply Fails

1. **Check credentials:** `aws sts get-caller-identity`
2. **Check state lock:** Delete .terraform.lock.hcl and retry
3. **Check backend:** S3 bucket accessible?
4. **Resource limits:** Check AWS service quotas

---

## Next Steps After Initial Apply

### 1. Update Secrets

```bash
# Generate session secret
openssl rand -hex 32

# Update in main.tf or via AWS Console
# EB Console → Configuration → Software → Environment properties
```

### 2. Deploy Your Application

```bash
cd /path/to/backend
eb init
eb deploy
```

### 3. Enable CloudFront (Optional)

Uncomment the CloudFront module block in main.tf and apply:

```bash
terraform apply
```

### 4. Set Up CI/CD

Configure GitHub Actions to deploy on push to main branch.

---

## Related Documentation

| Resource | Link |
|----------|------|
| VPC Module | [modules/vpc/README.md](../../modules/vpc/README.md) |
| S3 Module | [modules/s3-frontend/README.md](../../modules/s3-frontend/README.md) |
| IAM Module | [modules/iam/README.md](../../modules/iam/README.md) |
| RDS Module | [modules/rds-postgres/README.md](../../modules/rds-postgres/README.md) |
| EB Module | [modules/eb-environment/README.md](../../modules/eb-environment/README.md) |
| CloudFront Module | [modules/cloudfront/README.md](../../modules/cloudfront/README.md) |
| Architecture Decisions | [ADR-001 through ADR-005](../../docs/adr/) |
