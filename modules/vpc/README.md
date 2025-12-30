# VPC Module

## Overview

This module creates a **Virtual Private Cloud (VPC)** - your own isolated section of the AWS cloud where you launch your resources. Think of a VPC as your private data center within AWS.

**Why do you need a VPC?**
- **Isolation:** Your resources are separated from other AWS customers
- **Security:** Control network traffic with security groups and NACLs
- **Connectivity:** Define how resources communicate with each other and the internet

---

## Architecture

```
┌─────────────────────────────────────────────────────────────────────────────────────┐
│                                     VPC (10.0.0.0/16)                                │
│                                     65,536 IP addresses                              │
│                                                                                      │
│    ┌──────────────────────────────────────┐ ┌──────────────────────────────────────┐ │
│    │       Availability Zone A            │ │       Availability Zone B            │ │
│    │       (us-east-1a)                   │ │       (us-east-1b)                   │ │
│    │                                      │ │                                      │ │
│    │  ┌────────────────────────────────┐  │ │  ┌────────────────────────────────┐  │ │
│    │  │   PUBLIC SUBNET (10.0.1.0/24)  │  │ │  │   PUBLIC SUBNET (10.0.2.0/24)  │  │ │
│    │  │   256 IPs                      │  │ │  │   256 IPs                      │  │ │
│    │  │                                │  │ │  │                                │  │ │
│    │  │   ┌─────────────┐              │  │ │  │   ┌─────────────┐              │  │ │
│    │  │   │     ALB     │◄─────────────┼──┼─┼──┼───│     ALB     │              │  │ │
│    │  │   └─────────────┘              │  │ │  │   └─────────────┘              │  │ │
│    │  │   ┌─────────────┐              │  │ │  │                                │  │ │
│    │  │   │ NAT Gateway │              │  │ │  │   (NAT in AZ-A for cost)       │  │ │
│    │  │   └─────────────┘              │  │ │  │                                │  │ │
│    │  └────────────────────────────────┘  │ │  └────────────────────────────────┘  │ │
│    │              │                       │ │              │                       │ │
│    │              ▼                       │ │              ▼                       │ │
│    │  ┌────────────────────────────────┐  │ │  ┌────────────────────────────────┐  │ │
│    │  │  PRIVATE SUBNET (10.0.10.0/24) │  │ │  │  PRIVATE SUBNET (10.0.11.0/24) │  │ │
│    │  │  256 IPs                       │  │ │  │  256 IPs                       │  │ │
│    │  │                                │  │ │  │                                │  │ │
│    │  │   ┌─────────────────────────┐  │  │ │  │   ┌─────────────────────────┐  │  │ │
│    │  │   │   Elastic Beanstalk     │  │  │ │  │   │   Elastic Beanstalk     │  │  │ │
│    │  │   │   EC2 Instances         │  │  │ │  │   │   EC2 Instances         │  │  │ │
│    │  │   │   (Node.js App)         │  │  │ │  │   │   (Node.js App)         │  │  │ │
│    │  │   └─────────────────────────┘  │  │ │  │   └─────────────────────────┘  │  │ │
│    │  └────────────────────────────────┘  │ │  └────────────────────────────────┘  │ │
│    │              │                       │ │              │                       │ │
│    │              ▼                       │ │              ▼                       │ │
│    │  ┌────────────────────────────────┐  │ │  ┌────────────────────────────────┐  │ │
│    │  │ DATABASE SUBNET (10.0.20.0/24) │  │ │  │ DATABASE SUBNET (10.0.21.0/24) │  │ │
│    │  │ 256 IPs - NO INTERNET ACCESS   │  │ │  │ 256 IPs - NO INTERNET ACCESS   │  │ │
│    │  │                                │  │ │  │                                │  │ │
│    │  │   ┌─────────────────────────┐  │  │ │  │   ┌─────────────────────────┐  │  │ │
│    │  │   │   RDS PostgreSQL        │  │  │ │  │   │   RDS (Multi-AZ         │  │  │ │
│    │  │   │   Primary               │◄─┼──┼─┼──┼──►│   Standby)              │  │  │ │
│    │  │   └─────────────────────────┘  │  │ │  │   └─────────────────────────┘  │  │ │
│    │  └────────────────────────────────┘  │ │  └────────────────────────────────┘  │ │
│    └──────────────────────────────────────┘ └──────────────────────────────────────┘ │
│                                                                                      │
│    ┌──────────────────┐                        ┌──────────────────┐                  │
│    │ Internet Gateway │◄───── INTERNET ───────►│ Users / Clients  │                  │
│    └──────────────────┘                        └──────────────────┘                  │
└─────────────────────────────────────────────────────────────────────────────────────┘
```

---

## Key Concepts Explained

### 1. VPC (Virtual Private Cloud)

**What it is:** Your private network in AWS with its own IP address range.

**CIDR Block:** `10.0.0.0/16`
- This gives you 65,536 IP addresses (10.0.0.0 - 10.0.255.255)
- The `/16` means the first 16 bits are fixed (10.0), the rest are yours

```
10.0.0.0/16 = 10.0.X.X where X can be 0-255
```

### 2. Subnets

**What they are:** Subdivisions of your VPC in specific Availability Zones.

**Why multiple subnets?**
- **High Availability:** If one AZ goes down, your app continues in another
- **Security Layers:** Different access rules for different tiers
- **Cost Optimization:** Only public subnets need internet-facing resources

| Subnet Type | CIDR | Purpose | Internet Access |
|-------------|------|---------|-----------------|
| **Public** | 10.0.1.0/24, 10.0.2.0/24 | ALB, NAT Gateway | ✅ Direct (IGW) |
| **Private** | 10.0.10.0/24, 10.0.11.0/24 | Application servers | ⚠️ Outbound only (NAT) |
| **Database** | 10.0.20.0/24, 10.0.21.0/24 | RDS instances | ❌ None |

### 3. Internet Gateway (IGW)

**What it is:** The "door" between your VPC and the public internet.

```
Internet ◄──► IGW ◄──► Public Subnets
```

**Rules:**
- Only ONE per VPC
- Attached to VPC, not subnets
- Resources need public IPs to use it

### 4. NAT Gateway

**What it is:** Allows private subnet resources to access the internet (for updates, API calls) without being directly accessible from the internet.

```
Private Subnet EC2 ──► NAT Gateway ──► IGW ──► Internet
                           │
                    (Has public IP)
```

**Why needed:**
- Your Node.js app needs to call OpenAI API, Stripe, etc.
- App needs to download npm packages, OS updates
- But you don't want the app directly exposed to the internet

**Cost Consideration:**
- NAT Gateway costs ~$32/month + data transfer
- For dev/staging: Use single NAT (this module's default)
- For production: Use one NAT per AZ for high availability

### 5. Route Tables

**What they are:** Rules that determine where network traffic goes.

| Destination | Target | Meaning |
|-------------|--------|---------|
| `10.0.0.0/16` | `local` | Traffic within VPC stays in VPC |
| `0.0.0.0/0` | `igw-xxx` | All other traffic goes to internet |
| `0.0.0.0/0` | `nat-xxx` | All other traffic goes through NAT |

**This module creates 3 route tables:**
1. **Public RT:** Routes to Internet Gateway
2. **Private RT:** Routes to NAT Gateway
3. **Database RT:** No external routes (isolated)

### 6. Security Groups

**What they are:** Virtual firewalls that control inbound/outbound traffic at the instance level.

```
┌─────────────────────────────────────────────────────────────┐
│                     SECURITY GROUPS                          │
│                                                              │
│  ┌─────────────┐    ┌─────────────┐    ┌─────────────┐      │
│  │   ALB SG    │───►│   App SG    │───►│   DB SG     │      │
│  │             │    │             │    │             │      │
│  │ IN: 80,443  │    │ IN: 80,8080 │    │ IN: 5432    │      │
│  │ FROM: 0.0.0.0│   │ FROM: ALB SG │    │ FROM: App SG│      │
│  └─────────────┘    └─────────────┘    └─────────────┘      │
│                                                              │
│  Traffic flows: Internet → ALB → App → Database             │
│  Each SG only allows traffic from the previous tier         │
└─────────────────────────────────────────────────────────────┘
```

---

## Security Groups Created

### ALB Security Group (`alb-sg`)

| Direction | Port | Protocol | Source | Purpose |
|-----------|------|----------|--------|---------|
| Inbound | 80 | TCP | `0.0.0.0/0` | HTTP (redirects to HTTPS) |
| Inbound | 443 | TCP | `0.0.0.0/0` | HTTPS traffic |
| Outbound | All | All | `0.0.0.0/0` | Health checks to app |

### Application Security Group (`app-sg`)

| Direction | Port | Protocol | Source | Purpose |
|-----------|------|----------|--------|---------|
| Inbound | 80 | TCP | `alb-sg` | HTTP from ALB only |
| Inbound | 8080 | TCP | `alb-sg` | App port from ALB |
| Inbound | 22 | TCP | (optional) | SSH access if enabled |
| Outbound | All | All | `0.0.0.0/0` | npm, API calls, etc. |

### Database Security Group (`db-sg`)

| Direction | Port | Protocol | Source | Purpose |
|-----------|------|----------|--------|---------|
| Inbound | 5432 | TCP | `app-sg` | PostgreSQL from app only |
| Outbound | All | All | `0.0.0.0/0` | AWS internal (backups) |

**Security Principle:** Each tier only accepts traffic from the tier above it. The database never receives traffic from the internet.

---

## Availability Zones

**What they are:** Physically separate data centers within an AWS region.

```
us-east-1 (N. Virginia Region)
├── us-east-1a  ← AZ A
├── us-east-1b  ← AZ B
├── us-east-1c
├── us-east-1d
├── us-east-1e
└── us-east-1f
```

**Why use multiple AZs?**
- Each AZ has independent power, cooling, networking
- If one AZ fails, your app continues in the other
- AWS SLA requires multi-AZ for high availability

This module uses 2 AZs by default (configurable via `az_count`).

---

## Usage

### Basic Usage (Dev Environment)

```hcl
module "vpc" {
  source = "../../modules/vpc"

  environment = "dev"

  # Cost-saving: Single NAT gateway
  single_nat_gateway = true

  tags = {
    Project = "ClientVault"
  }
}
```

### Production Usage (High Availability)

```hcl
module "vpc" {
  source = "../../modules/vpc"

  environment = "prod"

  # High availability: NAT gateway per AZ
  single_nat_gateway = false
  az_count           = 3  # Use 3 AZs for even better HA

  # Enable monitoring
  enable_flow_logs = true
  flow_logs_retention_days = 90

  tags = {
    Project     = "ClientVault"
    Environment = "prod"
  }
}
```

### Custom CIDR Blocks

```hcl
module "vpc" {
  source = "../../modules/vpc"

  environment = "dev"
  vpc_cidr    = "172.16.0.0/16"  # Different from default

  tags = {
    Project = "ClientVault"
  }
}
```

### With SSH Access (Development Only)

```hcl
module "vpc" {
  source = "../../modules/vpc"

  environment = "dev"

  # Enable SSH for debugging
  enable_ssh_access = true
  ssh_cidr_blocks   = ["203.0.113.50/32"]  # Your office IP only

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
| `tags` | map(string) | `{}` | Tags for all resources |

### VPC Configuration

| Variable | Type | Default | Description |
|----------|------|---------|-------------|
| `vpc_cidr` | string | `"10.0.0.0/16"` | VPC CIDR block |
| `az_count` | number | `2` | Number of Availability Zones |
| `availability_zones` | list(string) | `[]` | Specific AZs (auto-selects if empty) |

### NAT Gateway

| Variable | Type | Default | Description |
|----------|------|---------|-------------|
| `enable_nat_gateway` | bool | `true` | Enable NAT for private subnets |
| `single_nat_gateway` | bool | `true` | Single NAT (true) or one per AZ (false) |

### Application

| Variable | Type | Default | Description |
|----------|------|---------|-------------|
| `app_port` | number | `8080` | Application port (for security group) |
| `enable_ssh_access` | bool | `false` | Allow SSH to app instances |
| `ssh_cidr_blocks` | list(string) | `[]` | IPs allowed for SSH |

### Monitoring

| Variable | Type | Default | Description |
|----------|------|---------|-------------|
| `enable_flow_logs` | bool | `false` | Enable VPC Flow Logs |
| `flow_logs_retention_days` | number | `30` | Days to retain flow logs |

---

## Outputs

### VPC

| Output | Description |
|--------|-------------|
| `vpc_id` | VPC ID (for other modules) |
| `vpc_cidr_block` | VPC CIDR block |
| `vpc_arn` | VPC ARN |

### Subnets

| Output | Description |
|--------|-------------|
| `public_subnet_ids` | List of public subnet IDs |
| `private_subnet_ids` | List of private subnet IDs |
| `database_subnet_ids` | List of database subnet IDs |
| `db_subnet_group_name` | RDS subnet group name |

### Security Groups

| Output | Description |
|--------|-------------|
| `alb_security_group_id` | ALB security group ID |
| `application_security_group_id` | App security group ID |
| `database_security_group_id` | Database security group ID |

### Gateways

| Output | Description |
|--------|-------------|
| `internet_gateway_id` | Internet Gateway ID |
| `nat_gateway_ids` | List of NAT Gateway IDs |
| `nat_gateway_public_ips` | NAT Gateway public IPs |

---

## Integration with Other Modules

### With RDS Module

```hcl
module "rds" {
  source = "../../modules/rds-postgres"

  # Use VPC outputs
  db_subnet_group_name = module.vpc.db_subnet_group_name
  security_group_ids   = [module.vpc.database_security_group_id]
}
```

### With Elastic Beanstalk Module

```hcl
module "eb" {
  source = "../../modules/eb-environment"

  # Use VPC outputs
  vpc_id             = module.vpc.vpc_id
  private_subnet_ids = module.vpc.private_subnet_ids
  public_subnet_ids  = module.vpc.public_subnet_ids
  security_group_id  = module.vpc.application_security_group_id
  alb_security_group_id = module.vpc.alb_security_group_id
}
```

---

## Cost Estimation

### Dev Environment (single_nat_gateway = true)

| Resource | Quantity | Monthly Cost |
|----------|----------|--------------|
| VPC | 1 | Free |
| Subnets | 6 | Free |
| Internet Gateway | 1 | Free |
| NAT Gateway | 1 | $32.40 |
| NAT Data Transfer | 10 GB | $0.45 |
| Elastic IPs | 1 | Free (if attached) |
| **Total** | | **~$33** |

### Production Environment (single_nat_gateway = false, az_count = 2)

| Resource | Quantity | Monthly Cost |
|----------|----------|--------------|
| NAT Gateway | 2 | $64.80 |
| NAT Data Transfer | 50 GB | $2.25 |
| VPC Flow Logs | 10 GB | $5.00 |
| **Total** | | **~$72** |

---

## VPC Flow Logs

When enabled, Flow Logs capture information about IP traffic:

```
version account-id interface-id srcaddr dstaddr srcport dstport protocol packets bytes start end action log-status
2 123456789012 eni-abc123 10.0.1.5 10.0.10.5 443 8080 6 10 840 1234567890 1234567900 ACCEPT OK
```

**Useful for:**
- Security auditing
- Troubleshooting connectivity issues
- Identifying suspicious traffic patterns
- Compliance requirements

---

## Common Issues

### "No NAT Gateway in subnet"

**Cause:** NAT Gateway must be in a public subnet with an Internet Gateway route.
**Solution:** This module handles this automatically.

### "Cannot delete VPC - has dependencies"

**Cause:** Resources (EC2, RDS, etc.) still exist in the VPC.
**Solution:** Destroy other modules first, then VPC.

### "Security group rule limit exceeded"

**Cause:** AWS limits security group rules to 60 inbound + 60 outbound.
**Solution:** Consolidate CIDR blocks or use prefix lists.

### "Insufficient IP addresses"

**Cause:** Subnet CIDR is too small for your workload.
**Solution:** Plan CIDR blocks carefully. This module uses /24 subnets (256 IPs each).

---

## Best Practices Implemented

1. **Multi-AZ deployment** - Resources spread across availability zones
2. **Layered security groups** - Each tier only accepts from previous tier
3. **Private subnets for compute** - No direct internet exposure
4. **Isolated database subnets** - No internet access at all
5. **Single NAT option** - Cost savings for non-production
6. **Flow logs option** - Security monitoring when needed
7. **Tagging** - All resources tagged for cost allocation
