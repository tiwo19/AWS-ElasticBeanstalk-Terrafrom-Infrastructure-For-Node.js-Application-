# RDS PostgreSQL Module

## Overview

This module creates an **Amazon RDS PostgreSQL** database instance - the managed relational database service that stores all your application data. RDS handles the heavy lifting of database administration: backups, patching, replication, and failover.

**Why RDS instead of self-managed PostgreSQL on EC2?**
- Automated backups with point-in-time recovery
- One-click Multi-AZ failover
- Automatic patching and maintenance
- Built-in monitoring and Performance Insights
- No server maintenance overhead

---

## Architecture

```
┌─────────────────────────────────────────────────────────────────────────────────────┐
│                              RDS PostgreSQL Module                                   │
│                                                                                      │
│  ┌─────────────────────────────────────────────────────────────────────────────┐   │
│  │                         VPC (Private Subnets Only)                           │   │
│  │                                                                              │   │
│  │    ┌─────────────────────────┐    ┌─────────────────────────┐               │   │
│  │    │   Database Subnet A     │    │   Database Subnet B     │               │   │
│  │    │   10.0.20.0/24         │    │   10.0.21.0/24          │               │   │
│  │    │                        │    │                         │               │   │
│  │    │  ┌──────────────────┐  │    │  ┌──────────────────┐   │               │   │
│  │    │  │  RDS Primary     │◄─┼────┼──│  RDS Standby     │   │               │   │
│  │    │  │  PostgreSQL 16   │  │    │  │  (Multi-AZ)      │   │               │   │
│  │    │  │                  │  │    │  │                  │   │               │   │
│  │    │  │  Port: 5432      │  │    │  │  Sync Replication│   │               │   │
│  │    │  └──────────────────┘  │    │  └──────────────────┘   │               │   │
│  │    └─────────────────────────┘    └─────────────────────────┘               │   │
│  │                 ▲                                                            │   │
│  │                 │ Port 5432                                                  │   │
│  │                 │                                                            │   │
│  │    ┌────────────┴─────────────────────────────────────────────┐             │   │
│  │    │              RDS Security Group                          │             │   │
│  │    │  Inbound: 5432 from Application Security Group ONLY      │             │   │
│  │    │  Outbound: All (for AWS internal operations)             │             │   │
│  │    └──────────────────────────────────────────────────────────┘             │   │
│  │                 ▲                                                            │   │
│  │                 │                                                            │   │
│  │    ┌────────────┴─────────────────────────────────────────────┐             │   │
│  │    │         Elastic Beanstalk EC2 Instances                  │             │   │
│  │    │         (Private Subnets - App Security Group)           │             │   │
│  │    └──────────────────────────────────────────────────────────┘             │   │
│  └─────────────────────────────────────────────────────────────────────────────┘   │
│                                                                                      │
│  ┌─────────────────────────────────────────────────────────────────────────────┐   │
│  │                    SSM Parameter Store (Secrets)                             │   │
│  │  /${env}/database/password         - Master password (SecureString)         │   │
│  │  /${env}/database/connection_string - Full connection URL (SecureString)    │   │
│  │  /${env}/database/host             - Database hostname                       │   │
│  │  /${env}/database/port             - Database port (5432)                    │   │
│  │  /${env}/database/name             - Database name                           │   │
│  │  /${env}/database/username         - Master username                         │   │
│  └─────────────────────────────────────────────────────────────────────────────┘   │
└─────────────────────────────────────────────────────────────────────────────────────┘
```

---

## What This Module Creates

### Core Resources

| Resource | Purpose |
|----------|---------|
| `aws_db_instance.postgres` | The RDS PostgreSQL instance |
| `aws_db_parameter_group.postgres` | Custom PostgreSQL configuration |
| `random_password.master_password` | Secure 32-character password |

### Network Resources (Optional)

| Resource | Purpose | Created When |
|----------|---------|--------------|
| `aws_db_subnet_group.this` | Subnet group for RDS | `create_db_subnet_group = true` |
| `aws_security_group.rds` | Firewall rules | `create_security_group = true` |

### Secrets Management

| Resource | Path | Type |
|----------|------|------|
| SSM Parameter | `/${env}/database/password` | SecureString |
| SSM Parameter | `/${env}/database/connection_string` | SecureString |
| SSM Parameter | `/${env}/database/host` | String |
| SSM Parameter | `/${env}/database/port` | String |
| SSM Parameter | `/${env}/database/name` | String |
| SSM Parameter | `/${env}/database/username` | String |

### Monitoring Resources (Optional)

| Resource | Purpose | Created When |
|----------|---------|--------------|
| `aws_iam_role.rds_monitoring` | Enhanced monitoring role | `enhanced_monitoring_interval > 0` |
| CloudWatch Alarms | CPU, storage, connections | `create_cloudwatch_alarms = true` |

---

## Instance Sizing Guide

### Development Environment

```hcl
instance_class        = "db.t3.medium"   # 2 vCPU, 4 GB RAM
allocated_storage     = 100              # 100 GB gp3
max_allocated_storage = 200              # Autoscale up to 200 GB
multi_az              = false            # Single AZ (cost saving)
```

**Monthly Cost:** ~$50-60

### Staging Environment

```hcl
instance_class        = "db.t3.large"    # 2 vCPU, 8 GB RAM
allocated_storage     = 200              # 200 GB gp3
max_allocated_storage = 500              # Autoscale up to 500 GB
multi_az              = false            # or true for pre-prod testing
```

**Monthly Cost:** ~$100-150

### Production Environment

```hcl
instance_class        = "db.r6g.large"   # 2 vCPU, 16 GB RAM (memory optimized)
allocated_storage     = 500              # 500 GB gp3
max_allocated_storage = 1000             # Autoscale up to 1 TB
multi_az              = true             # Automatic failover
```

**Monthly Cost:** ~$300-400

---

## Usage

### Basic Usage (Dev Environment)

```hcl
module "rds" {
  source = "../../modules/rds-postgres"

  environment  = "dev"
  project_name = "clientvault"

  # Use VPC module's subnet group and security group
  db_subnet_group_name = module.vpc.db_subnet_group_name
  security_group_ids   = [module.vpc.database_security_group_id]

  # Dev-friendly settings
  instance_class = "db.t3.medium"
  multi_az       = false

  tags = {
    Project = "ClientVault"
  }
}
```

### Production Usage

```hcl
module "rds" {
  source = "../../modules/rds-postgres"

  environment  = "prod"
  project_name = "clientvault"

  # Network
  db_subnet_group_name = module.vpc.db_subnet_group_name
  security_group_ids   = [module.vpc.database_security_group_id]

  # Production sizing
  instance_class        = "db.r6g.large"
  allocated_storage     = 500
  max_allocated_storage = 1000
  multi_az              = true

  # Enhanced backup
  backup_retention_period = 30

  # Monitoring
  performance_insights_enabled          = true
  performance_insights_retention_period = 731  # 2 years
  enhanced_monitoring_interval          = 15   # Every 15 seconds

  # Alarms
  create_cloudwatch_alarms = true
  alarm_sns_topic_arns     = [aws_sns_topic.alerts.arn]

  # Security
  iam_database_authentication_enabled = true
  kms_key_id                          = aws_kms_key.rds.arn

  tags = {
    Project     = "ClientVault"
    Environment = "prod"
  }
}
```

### With New Security Group

```hcl
module "rds" {
  source = "../../modules/rds-postgres"

  environment = "dev"

  # Create new security group
  create_security_group          = true
  vpc_id                         = module.vpc.vpc_id
  application_security_group_ids = [module.vpc.application_security_group_id]

  # Use existing subnet group from VPC module
  db_subnet_group_name = module.vpc.db_subnet_group_name

  tags = {
    Project = "ClientVault"
  }
}
```

---

## Connecting from Your Application

### Node.js with SSM Parameter Store

```javascript
const { SSMClient, GetParameterCommand } = require('@aws-sdk/client-ssm');
const { Pool } = require('pg');

async function createDatabasePool() {
  const ssm = new SSMClient({ region: 'us-east-1' });
  
  // Fetch connection string from SSM
  const response = await ssm.send(new GetParameterCommand({
    Name: '/dev/database/connection_string',
    WithDecryption: true
  }));
  
  return new Pool({
    connectionString: response.Parameter.Value,
    max: 20,
    idleTimeoutMillis: 30000,
    connectionTimeoutMillis: 2000,
  });
}
```

### Environment Variables (Elastic Beanstalk)

```bash
# In your EB environment configuration
DATABASE_URL=$(aws ssm get-parameter --name /dev/database/connection_string --with-decryption --query Parameter.Value --output text)
```

### Direct Connection String Format

```
postgresql://dbadmin:<password>@clientvault-dev-postgres.xxxxx.us-east-1.rds.amazonaws.com:5432/clientvault
```

---

## Variables Reference

### Required Variables

| Variable | Type | Description |
|----------|------|-------------|
| `environment` | string | Environment name (dev, staging, prod) |

### Database Configuration

| Variable | Type | Default | Description |
|----------|------|---------|-------------|
| `engine_version` | string | `"16.4"` | PostgreSQL version |
| `instance_class` | string | `"db.t3.medium"` | Instance type |
| `database_name` | string | `"clientvault"` | Initial database name |
| `master_username` | string | `"dbadmin"` | Master user |
| `multi_az` | bool | `false` | High availability |

### Storage Configuration

| Variable | Type | Default | Description |
|----------|------|---------|-------------|
| `allocated_storage` | number | `100` | Initial storage (GB) |
| `max_allocated_storage` | number | `500` | Max autoscale storage (GB) |
| `storage_type` | string | `"gp3"` | Storage type |
| `kms_key_id` | string | `""` | Custom KMS key |

### Network Configuration

| Variable | Type | Default | Description |
|----------|------|---------|-------------|
| `db_subnet_group_name` | string | `""` | Existing subnet group |
| `security_group_ids` | list(string) | `[]` | Existing security groups |
| `create_db_subnet_group` | bool | `false` | Create new subnet group |
| `create_security_group` | bool | `false` | Create new security group |

### Backup Configuration

| Variable | Type | Default | Description |
|----------|------|---------|-------------|
| `backup_retention_period` | number | `7` | Days to keep backups |
| `backup_window` | string | `"03:00-04:00"` | Daily backup time (UTC) |
| `maintenance_window` | string | `"sun:04:00-sun:05:00"` | Maintenance time (UTC) |

### Monitoring Configuration

| Variable | Type | Default | Description |
|----------|------|---------|-------------|
| `performance_insights_enabled` | bool | `true` | Enable Performance Insights |
| `enhanced_monitoring_interval` | number | `60` | Monitoring interval (seconds) |
| `cloudwatch_logs_exports` | list(string) | `["postgresql", "upgrade"]` | Logs to export |
| `create_cloudwatch_alarms` | bool | `false` | Create monitoring alarms |

---

## Outputs Reference

### Connection Outputs

| Output | Description |
|--------|-------------|
| `db_endpoint` | Full endpoint (host:port) |
| `db_address` | Hostname only |
| `db_port` | Port number (5432) |
| `db_name` | Database name |

### SSM Parameter Paths

| Output | Description |
|--------|-------------|
| `ssm_parameter_password_path` | Path to password parameter |
| `ssm_parameter_connection_string_path` | Path to connection string |
| `ssm_parameter_host_path` | Path to host parameter |

### Resource Identifiers

| Output | Description |
|--------|-------------|
| `db_instance_id` | RDS instance ID |
| `db_instance_arn` | RDS instance ARN |
| `db_instance_resource_id` | Resource ID (for IAM auth) |

---

## Security Features

### Encryption at Rest
- Storage encrypted with AES-256
- Use custom KMS key for compliance requirements
- SSM parameters encrypted with SecureString

### Encryption in Transit
- SSL/TLS enforced for connections
- RDS certificates automatically managed

### Network Security
- Deployed in private subnets (no public IP)
- Security group allows only application tier access
- No internet accessibility

### Access Control
- Random 32-character password generated
- Password stored in SSM Parameter Store (encrypted)
- Optional IAM database authentication
- Deletion protection for production

---

## Backup & Recovery

### Automated Backups

| Feature | Default | Description |
|---------|---------|-------------|
| Retention | 7 days | Configurable up to 35 days |
| Window | 03:00-04:00 UTC | Daily backup window |
| PITR | Enabled | Point-in-time recovery |

### Manual Snapshots

```bash
# Create manual snapshot
aws rds create-db-snapshot \
  --db-instance-identifier clientvault-dev-postgres \
  --db-snapshot-identifier clientvault-dev-manual-2024-12-26
```

### Restore from Snapshot

```bash
# Restore to new instance
aws rds restore-db-instance-from-db-snapshot \
  --db-instance-identifier clientvault-dev-restored \
  --db-snapshot-identifier clientvault-dev-manual-2024-12-26
```

---

## Cost Estimation

### Dev Environment

| Component | Cost/Month |
|-----------|------------|
| db.t3.medium (On-Demand) | $29.20 |
| 100 GB gp3 Storage | $10.00 |
| Backup Storage (7 days) | ~$5.00 |
| Performance Insights (7 days) | Free |
| Enhanced Monitoring | ~$3.00 |
| **Total** | **~$47/month** |

### Production Environment

| Component | Cost/Month |
|-----------|------------|
| db.r6g.large Multi-AZ | $262.80 |
| 500 GB gp3 Storage | $50.00 |
| Backup Storage (30 days) | ~$50.00 |
| Performance Insights (731 days) | $5.00 |
| Enhanced Monitoring | ~$15.00 |
| **Total** | **~$383/month** |

---

## Common Operations

### Change Instance Class (Vertical Scaling)

```bash
# Via AWS CLI (causes brief downtime unless Multi-AZ)
aws rds modify-db-instance \
  --db-instance-identifier clientvault-dev-postgres \
  --db-instance-class db.t3.large \
  --apply-immediately
```

### Enable Multi-AZ

```bash
aws rds modify-db-instance \
  --db-instance-identifier clientvault-prod-postgres \
  --multi-az \
  --apply-immediately
```

### Force Failover (Multi-AZ Only)

```bash
aws rds reboot-db-instance \
  --db-instance-identifier clientvault-prod-postgres \
  --force-failover
```

---

## Troubleshooting

### Cannot Connect to Database

1. **Check Security Group:** Ensure app security group is allowed inbound on 5432
2. **Check Subnet:** RDS must be in database subnets, app in private subnets
3. **Check Credentials:** Verify password from SSM Parameter Store
4. **Check Network:** Ensure NAT Gateway is working (for RDS internal operations)

### Performance Issues

1. Enable Performance Insights to identify slow queries
2. Check CloudWatch metrics for CPU, memory, IOPS
3. Review parameter group settings (max_connections, shared_buffers)
4. Consider scaling up instance class or enabling Multi-AZ read replicas

### Storage Full

- Enable storage autoscaling: `max_allocated_storage > allocated_storage`
- Review and archive old data
- Check for bloated tables: `VACUUM ANALYZE`

---

## Terraform Concatenation Methods Explained

This module uses several **string interpolation and concatenation** techniques. Understanding these is crucial for working with Terraform effectively.

### 1. Basic String Interpolation `${...}`

**Syntax:** `"${expression}"`

**Purpose:** Embed a variable or expression inside a string.

```hcl
# Example from this module
name = "${var.environment}-rds-subnet-group"

# How it works:
# var.environment = "dev"
# Result: "dev-rds-subnet-group"
```

**Breakdown:**
```
"${var.environment}-rds-subnet-group"
  │        │            │
  │        │            └── Literal string (stays as-is)
  │        └── Variable reference (gets replaced with value)
  └── Interpolation marker (tells Terraform: "evaluate this")
```

---

### 2. Concatenating Multiple Variables

```hcl
# Example: Building ARN for RDS IAM authentication
"arn:aws:rds-db:${var.aws_region}:${var.aws_account_id}:dbuser:${var.rds_resource_id}/*"

# With values:
# var.aws_region = "us-east-1"
# var.aws_account_id = "123456789012"
# var.rds_resource_id = "db-ABCDEFGHIJKLMNOP"

# Result:
# "arn:aws:rds-db:us-east-1:123456789012:dbuser:db-ABCDEFGHIJKLMNOP/*"
```

**Visual Breakdown:**
```
"arn:aws:rds-db:${var.aws_region}:${var.aws_account_id}:dbuser:${var.rds_resource_id}/*"
 ├───────────────┤├────────────┤├├────────────────┤├───────┤├────────────────────┤├──┤
 │                │              │                  │        │                    │
 Literal          Variable       Literal            Variable Literal              Variable + Literal
```

---

### 3. Conditional Expression (Ternary Operator)

**Syntax:** `condition ? true_value : false_value`

**Purpose:** Choose between two values based on a condition.

```hcl
# Example from this module
multi_az = var.environment == "prod" ? true : false

# How it works:
# If environment is "prod" → multi_az = true
# If environment is anything else → multi_az = false
```

**Complex Example from SSM Parameter:**
```hcl
key_id = var.ssm_kms_key_id != "" ? var.ssm_kms_key_id : null

# Breakdown:
# var.ssm_kms_key_id != ""     ← Condition: Is KMS key ID provided?
# ?                            ← If true...
# var.ssm_kms_key_id           ← Use the provided KMS key
# :                            ← If false...
# null                         ← Use null (AWS managed key)
```

**Visual:**
```
var.ssm_kms_key_id != "" ? var.ssm_kms_key_id : null
├────────────────────────┤ ├──────────────────┤ ├────┤
│                        │ │                  │ │
Condition                │ Value if true     │ Value if false
                         │                   │
                    "then"               "else"
```

---

### 4. Conditional Resource Creation with `count`

**Syntax:** `count = condition ? 1 : 0`

**Purpose:** Create a resource only if a condition is true.

```hcl
# Example: Only create security group if create_security_group = true
resource "aws_security_group" "rds" {
  count = var.create_security_group ? 1 : 0
  
  name   = "${var.environment}-rds-sg"
  vpc_id = var.vpc_id
}

# If create_security_group = true  → count = 1 → Creates 1 security group
# If create_security_group = false → count = 0 → Creates 0 (skips resource)
```

**Accessing Resources with count:**
```hcl
# When count is used, resource becomes a list
# Access with [0] to get the first (and only) element

security_group_ids = var.create_security_group ? [aws_security_group.rds[0].id] : var.security_group_ids
                                                  │                     │
                                                  └── Resource name     └── Index [0] required!
```

---

### 5. For Expressions (Loop Transformations)

**Syntax:** `[for item in list : expression]`

**Purpose:** Transform a list into a new list.

```hcl
# Example from IAM module: Add "/*" to each bucket ARN
s3_resources = [
  for arn in var.s3_bucket_arns : [arn, "${arn}/*"]
]

# Input:
# var.s3_bucket_arns = ["arn:aws:s3:::bucket1", "arn:aws:s3:::bucket2"]

# Output (before flatten):
# [
#   ["arn:aws:s3:::bucket1", "arn:aws:s3:::bucket1/*"],
#   ["arn:aws:s3:::bucket2", "arn:aws:s3:::bucket2/*"]
# ]
```

**Visual Breakdown:**
```
[ for arn in var.s3_bucket_arns : [arn, "${arn}/*"] ]
  ├──┤ ├──┤ ├──────────────────┤ ├────────────────┤
  │    │    │                    │
  │    │    │                    └── Expression: Create a list with arn and arn/*
  │    │    └── Source list to iterate over
  │    └── Loop variable (each item called "arn")
  └── Keyword "for"
```

---

### 6. Flatten Function

**Syntax:** `flatten([[list1], [list2], ...])`

**Purpose:** Convert nested lists into a single flat list.

```hcl
# Before flatten:
# [
#   ["arn:aws:s3:::bucket1", "arn:aws:s3:::bucket1/*"],
#   ["arn:aws:s3:::bucket2", "arn:aws:s3:::bucket2/*"]
# ]

# After flatten:
# [
#   "arn:aws:s3:::bucket1",
#   "arn:aws:s3:::bucket1/*",
#   "arn:aws:s3:::bucket2",
#   "arn:aws:s3:::bucket2/*"
# ]

# Full expression:
s3_resources = flatten([
  for arn in var.s3_bucket_arns : [arn, "${arn}/*"]
])
```

---

### 7. Join Function

**Syntax:** `join(separator, list)`

**Purpose:** Convert a list to a single string with a separator.

```hcl
# Example: Subnet IDs for Elastic Beanstalk
public_subnets = join(",", module.vpc.public_subnet_ids)

# Input:
# module.vpc.public_subnet_ids = ["subnet-abc123", "subnet-def456"]

# Output:
# "subnet-abc123,subnet-def456"
```

**Why this is useful:** Many AWS services expect comma-separated strings, not lists.

---

### 8. Split Function (Opposite of Join)

**Syntax:** `split(separator, string)`

**Purpose:** Convert a string into a list.

```hcl
# Example: Get major version from engine version
family = "postgres${split(".", var.engine_version)[0]}"

# How it works:
# var.engine_version = "16.4"
# split(".", "16.4") = ["16", "4"]
# split(".", "16.4")[0] = "16"
# Result: "postgres16"
```

**Visual:**
```
split(".", var.engine_version)[0]
├────┤├──┤ ├──────────────────┤├──┤
│     │    │                   │
│     │    │                   └── Index: Get first element
│     │    └── String to split
│     └── Separator: Split on periods
└── Function name
```

---

### 9. Length Function for Conditional Logic

**Syntax:** `length(list) > 0`

**Purpose:** Check if a list has any elements.

```hcl
# Example: Only create S3 policy if buckets are provided
resource "aws_iam_policy" "s3_access" {
  count = length(var.s3_bucket_arns) > 0 ? 1 : 0
  
  # Only created if s3_bucket_arns has at least one item
}
```

---

### 10. Coalesce and Null Handling

**Syntax:** `coalesce(val1, val2, val3, ...)`

**Purpose:** Return the first non-null, non-empty value.

```hcl
# Example: Use provided value or fall back to default
db_name = coalesce(var.database_name, "defaultdb")

# If var.database_name = "myapp" → Result: "myapp"
# If var.database_name = "" → Result: "defaultdb"
# If var.database_name = null → Result: "defaultdb"
```

---

### 11. Complex Combined Example (Connection String)

Let's break down the most complex concatenation in this module:

```hcl
value = "postgresql://${var.master_username}:${random_password.master_password.result}@${aws_db_instance.postgres.endpoint}/${var.database_name}"
```

**Step-by-Step Breakdown:**

```
"postgresql://${var.master_username}:${random_password.master_password.result}@${aws_db_instance.postgres.endpoint}/${var.database_name}"
 ├───────────┤├────────────────────┤├├──────────────────────────────────────┤├├───────────────────────────────────┤├├────────────────────┤
 │            │                     ││                                        ││                                     ││
 │            │                     ││                                        ││                                     │└── Database name (clientvault)
 │            │                     ││                                        │└── Literal "/"
 │            │                     ││                                        └── RDS endpoint (host:port)
 │            │                     │└── Literal "@"
 │            │                     └── Random password (secure, 32 chars)
 │            └── Master username (dbadmin)
 └── Protocol prefix

# Final Result Example:
# "postgresql://dbadmin:xK9#mP2$vL5@nQ8!@clientvault-dev-postgres.xxxxx.us-east-1.rds.amazonaws.com:5432/clientvault"
```

---

### 12. Merge Function for Tags

**Syntax:** `merge(map1, map2, ...)`

**Purpose:** Combine multiple maps/objects into one.

```hcl
# Example: Combine common tags with resource-specific tags
tags = merge(local.common_tags, {
  Name = "${var.environment}-rds-subnet-group"
})

# local.common_tags = { Environment = "dev", ManagedBy = "terraform" }
# Result:
# {
#   Environment = "dev"
#   ManagedBy   = "terraform"
#   Name        = "dev-rds-subnet-group"
# }
```

**Note:** If both maps have the same key, the second map's value wins.

---

### Quick Reference Table

| Method | Syntax | Use Case |
|--------|--------|----------|
| **Interpolation** | `"${var.x}"` | Embed variable in string |
| **Ternary** | `a ? b : c` | Conditional value |
| **Count** | `count = x ? 1 : 0` | Conditional resource |
| **For** | `[for x in y : expr]` | Transform lists |
| **Flatten** | `flatten([[a], [b]])` | Un-nest lists |
| **Join** | `join(",", list)` | List to string |
| **Split** | `split(".", str)` | String to list |
| **Length** | `length(list) > 0` | Check if list has items |
| **Coalesce** | `coalesce(a, b)` | First non-null value |
| **Merge** | `merge(map1, map2)` | Combine maps |

---

## Best Practices Implemented

1. ✅ **No public accessibility** - RDS in private subnets only
2. ✅ **Encrypted storage** - AES-256 encryption at rest
3. ✅ **Random password** - 32-character secure password
4. ✅ **Secrets in SSM** - No hardcoded credentials
5. ✅ **Automated backups** - 7-day retention (configurable)
6. ✅ **Performance monitoring** - Performance Insights enabled
7. ✅ **Deletion protection** - Auto-enabled for production
8. ✅ **Final snapshot** - Required for production deletions
9. ✅ **Parameter tuning** - Custom parameter group for optimization
10. ✅ **Storage autoscaling** - Automatic expansion when needed
