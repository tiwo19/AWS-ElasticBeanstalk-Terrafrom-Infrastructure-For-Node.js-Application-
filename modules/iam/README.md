# IAM Module

## Overview

This Terraform module creates IAM roles, policies, and instance profiles required for deploying the **Work Digital Client Vault** application on AWS using Elastic Beanstalk. The module follows AWS security best practices, implementing **least-privilege access** and **environment isolation**.

---

## Architecture Context

As documented in our [Architecture Overview](../../Architecture%20Overview%20–%20AWS%20Deployment.md), the application consists of:

- **Frontend**: React/Vite static assets served via S3 + CloudFront
- **Backend**: Node.js/Express on Elastic Beanstalk
- **Database**: PostgreSQL on Amazon RDS
- **Storage**: S3 for documents and uploads

This IAM module provides the identity and access management foundation for the Elastic Beanstalk backend component.

```
┌─────────────────────────────────────────────────────────────────┐
│                     IAM Module Creates                          │
├─────────────────────────────────────────────────────────────────┤
│                                                                 │
│  ┌─────────────────────┐     ┌─────────────────────┐           │
│  │  EB Service Role    │     │   EB EC2 Role       │           │
│  │  ─────────────────  │     │   ─────────────     │           │
│  │  • Enhanced Health  │     │   • S3 Access       │           │
│  │  • Managed Updates  │     │   • RDS Connect     │           │
│  └─────────────────────┘     │   • CloudWatch Logs │           │
│                              │   • SSM Parameters  │           │
│                              │   • Web/Worker Tier │           │
│                              └──────────┬──────────┘           │
│                                         │                       │
│                              ┌──────────▼──────────┐           │
│                              │  Instance Profile   │           │
│                              │  (attached to EC2)  │           │
│                              └─────────────────────┘           │
└─────────────────────────────────────────────────────────────────┘
```

---

## Features

| Feature | Description |
|---------|-------------|
| **Least Privilege** | All policies scoped to specific resources, no wildcard permissions |
| **Environment Isolation** | Resources namespaced by environment (dev/staging/prod) |
| **Input Validation** | Variables validated to prevent misconfigurations |
| **Conditional Resources** | Policies only created when needed (S3, RDS IAM auth) |
| **Consistent Tagging** | All resources tagged for cost tracking and management |
| **Future-Proof** | Feature flags for optional capabilities |

---

## Resources Created

### IAM Roles

| Resource | Purpose |
|----------|---------|
| `aws_iam_role.eb_ec2_role` | Role assumed by EC2 instances in Elastic Beanstalk |
| `aws_iam_role.eb_service_role` | Role used by Elastic Beanstalk service |
| `aws_iam_instance_profile.eb_instance_profile` | Instance profile attached to EC2 instances |

### IAM Policies (Custom)

| Resource | Purpose | Conditional |
|----------|---------|-------------|
| `aws_iam_policy.s3_access` | Access to application S3 buckets | Yes - requires `s3_bucket_arns` |
| `aws_iam_policy.rds_access` | IAM authentication to RDS | Yes - requires `enable_rds_iam_auth` |
| `aws_iam_policy.cloudwatch_logs` | Write logs to CloudWatch | No - always created |
| `aws_iam_policy.ssm_policy` | Read secrets from SSM Parameter Store | No - always created |

### AWS Managed Policies (Attached)

| Policy ARN | Role | Purpose | Conditional |
|------------|------|---------|-------------|
| `AWSElasticBeanstalkEnhancedHealth` | Service | Health monitoring | No |
| `AWSElasticBeanstalkManagedUpdatesCustomerRolePolicy` | Service | Platform updates | No |
| `AWSElasticBeanstalkWebTier` | EC2 | Web server capabilities | No |
| `AWSElasticBeanstalkWorkerTier` | EC2 | Background job processing | Yes |
| `AWSElasticBeanstalkMulticontainerDocker` | EC2 | Docker support | Yes |

---

## Usage

### Basic Usage (Development)

```hcl
module "iam" {
  source = "../../modules/iam"

  environment    = "dev"
  aws_region     = "us-east-1"
  aws_account_id = "123456789012"

  tags = {
    Project = "ClientVault"
    Owner   = "Platform Team"
  }
}
```

### Production Usage (Full Configuration)

```hcl
module "iam" {
  source = "../../modules/iam"

  environment    = "prod"
  aws_region     = "us-east-1"
  aws_account_id = "123456789012"

  # S3 buckets for document storage
  s3_bucket_arns = [
    module.s3_frontend.bucket_arn,
    module.s3_documents.bucket_arn
  ]

  # CloudWatch log groups
  cloudwatch_log_group_arns = [
    "arn:aws:logs:us-east-1:123456789012:log-group:/aws/elasticbeanstalk/prod-app"
  ]

  # RDS IAM authentication
  enable_rds_iam_auth = true
  rds_resource_id     = module.rds.resource_id  # e.g., "db-ABCDEFGHIJKLMNOP"

  # SSM Parameter Store path
  ssm_parameter_path_prefix = "/clientvault/prod"

  # Feature flags
  create_eb_worker_role           = true   # Enable for background jobs
  create_multicontainer_docker_role = false # Not using multi-container

  tags = {
    Project     = "ClientVault"
    Environment = "prod"
    Owner       = "Platform Team"
    CostCenter  = "Engineering"
  }
}
```

### Using Outputs

```hcl
# In your Elastic Beanstalk module
resource "aws_elastic_beanstalk_environment" "app" {
  # ... other configuration ...

  setting {
    namespace = "aws:autoscaling:launchconfiguration"
    name      = "IamInstanceProfile"
    value     = module.iam.eb_instance_profile_name
  }

  setting {
    namespace = "aws:elasticbeanstalk:environment"
    name      = "ServiceRole"
    value     = module.iam.eb_service_role_arn
  }
}
```

---

## Input Variables

### Required Variables

| Name | Type | Description |
|------|------|-------------|
| `environment` | `string` | Environment name. Must be `dev`, `staging`, or `prod` |
| `aws_region` | `string` | AWS region (e.g., `us-east-1`) |
| `aws_account_id` | `string` | 12-digit AWS Account ID |

### Optional Variables

| Name | Type | Default | Description |
|------|------|---------|-------------|
| `s3_bucket_arns` | `list(string)` | `[]` | S3 bucket ARNs for access policy. If empty, S3 policy is not created |
| `cloudwatch_log_group_arns` | `list(string)` | `[]` | CloudWatch Log Group ARNs. Defaults to `/${environment}/*` |
| `rds_resource_id` | `string` | `""` | RDS resource ID for IAM authentication |
| `enable_rds_iam_auth` | `bool` | `false` | Enable RDS IAM authentication policy |
| `ssm_parameter_path_prefix` | `string` | `""` | SSM path prefix. Defaults to `/${environment}` |
| `tags` | `map(string)` | `{}` | Tags applied to all resources |
| `create_eb_worker_role` | `bool` | `true` | Attach worker tier policy |
| `create_multicontainer_docker_role` | `bool` | `false` | Attach Docker policy |

### Variable Validation

All required variables include validation rules:

```hcl
# Environment must be valid
variable "environment" {
  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Environment must be one of: dev, staging, prod."
  }
}

# AWS Account ID must be 12 digits
variable "aws_account_id" {
  validation {
    condition     = can(regex("^[0-9]{12}$", var.aws_account_id))
    error_message = "AWS Account ID must be a 12-digit number."
  }
}
```

---

## Output Values

| Name | Description |
|------|-------------|
| `eb_ec2_role_arn` | ARN of the EC2 IAM role |
| `eb_ec2_role_name` | Name of the EC2 IAM role |
| `eb_ec2_role_id` | Unique ID of the EC2 IAM role |
| `eb_instance_profile_arn` | ARN of the instance profile |
| `eb_instance_profile_name` | Name of the instance profile |
| `eb_instance_profile_id` | Unique ID of the instance profile |
| `eb_service_role_arn` | ARN of the EB service role |
| `eb_service_role_name` | Name of the EB service role |
| `s3_access_policy_arn` | ARN of S3 policy (null if not created) |
| `rds_access_policy_arn` | ARN of RDS policy (null if not created) |
| `cloudwatch_logs_policy_arn` | ARN of CloudWatch Logs policy |
| `ssm_policy_arn` | ARN of SSM Parameter Store policy |
| `iam_summary` | Summary object for debugging |

---

## Security Considerations

### Least Privilege Implementation

This module implements least privilege by:

1. **No Wildcard Resources** - All policies specify exact resource ARNs
2. **Environment Scoping** - Resources namespaced by environment
3. **Conditional Policies** - Policies only created when needed
4. **Action Restrictions** - Only required actions granted

### Policy Scope Comparison

| Policy | Before (Problematic) | After (Least Privilege) |
|--------|---------------------|------------------------|
| S3 | `arn:aws:s3:::*` | Specific bucket ARNs only |
| RDS | `Resource = "*"` | Scoped to environment instances |
| CloudWatch | `arn:aws:logs:*:*:*` | Scoped to environment log groups |
| SSM | `arn:aws:ssm:*:*:*` | Scoped to environment path |

### ADR Reference

This module implements decisions from:
- **ADR-005**: Secrets Management Strategy (SSM Parameter Store support)
- **ADR-002**: Backend Deployment Platform (Elastic Beanstalk roles)

---

## Troubleshooting

### Common Issues

#### 1. "Invalid AWS Account ID" Error

```
Error: AWS Account ID must be a 12-digit number.
```

**Solution**: Ensure `aws_account_id` is exactly 12 digits without dashes or spaces.

```hcl
aws_account_id = "123456789012"  # Correct
aws_account_id = "1234-5678-9012" # Wrong
```

#### 2. S3 Access Denied

```
AccessDenied: User is not authorized to perform: s3:GetObject
```

**Solution**: Ensure the bucket ARN is correctly passed:

```hcl
s3_bucket_arns = [
  "arn:aws:s3:::my-bucket-name"  # No trailing slash
]
```

#### 3. RDS IAM Authentication Fails

**Solution**: Ensure both `enable_rds_iam_auth` and `rds_resource_id` are set:

```hcl
enable_rds_iam_auth = true
rds_resource_id     = "db-ABCDEFGHIJKLMNOP"
```

#### 4. SSM Parameter Not Found

```
ParameterNotFound: Parameter /prod/database/password does not exist
```

**Solution**: Verify the `ssm_parameter_path_prefix` matches your parameter paths:

```hcl
ssm_parameter_path_prefix = "/clientvault/prod"
# Parameters should be: /clientvault/prod/database/password
```

---

## Migration Guide

### From Previous Version

If upgrading from the previous module version, note these breaking changes:

| Change | Old | New |
|--------|-----|-----|
| S3 bucket variable | `s3_bucket_arn` (string) | `s3_bucket_arns` (list) |
| RDS policy | Always created | Conditional on `enable_rds_iam_auth` |
| Environment | Had default `"dev"` | Now required, no default |
| Account ID | Had default `""` | Now required with validation |

### Update Your Configuration

```hcl
# Before
module "iam" {
  source         = "../../modules/iam"
  s3_bucket_arn  = module.s3.bucket_arn
}

# After
module "iam" {
  source          = "../../modules/iam"
  environment     = "dev"              # Now required
  aws_region      = "us-east-1"        # Now required
  aws_account_id  = "123456789012"     # Now required
  s3_bucket_arns  = [module.s3.bucket_arn]  # Now a list
}
```

---

## Cost Implications

IAM resources are **free** in AWS. This module creates:

- IAM Roles: Free
- IAM Policies: Free
- Instance Profiles: Free

The only costs are from the resources these roles grant access to (S3, RDS, CloudWatch Logs).

---

## Related Modules

| Module | Relationship |
|--------|--------------|
| `eb-environment` | Uses `eb_instance_profile_name` and `eb_service_role_arn` |
| `rds-postgres` | Provides `rds_resource_id` for IAM auth |
| `s3-frontend` | Provides bucket ARNs for S3 policy |

---

## Future Enhancements

- [ ] Add support for KMS key access policies
- [ ] Add support for SQS/SNS access for worker tier
- [ ] Add support for Secrets Manager as SSM alternative
- [ ] Add cross-account access policies for CI/CD

---

## Contributing

When modifying this module:

1. Run `terraform fmt` before committing
2. Update this README with any new variables/outputs
3. Test in `dev` environment before applying to `staging`/`prod`
4. Update version constraints if adding new AWS provider features

---

## Version History

| Version | Date | Changes |
|---------|------|---------|
| 1.1.0 | 2024-12-25 | Added input validation, conditional policies, least-privilege |
| 1.0.0 | 2024-12-20 | Initial release |
