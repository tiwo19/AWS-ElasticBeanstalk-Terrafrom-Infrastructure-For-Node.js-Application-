# Infrastructure as Code

This directory contains Terraform configurations for provisioning and managing infrastructurefor the application when hosted on AWS.

The goal is to provide a **repeatable, secure, and scalable setup** for deploying the React frontend, Node.js backend, and PostgreSQL database across multiple environments.

## Directory Structure

```
Infra/
├── modules/                  # Reusable Terraform modules
│   ├── alb/                  # Application Load Balancer module
│   ├── s3-frontend/          # S3 bucket for frontend hosting
│   ├── rds-postgres/         # RDS PostgreSQL database module
│   ├── iam/                  # IAM roles and policies
│   └── eb-environment/       # Elastic Beanstalk environment module
├── envs/                     # Environment-specific configurations
│   ├── dev/                  # Development environment
│   └── staging/              # Staging environment
└── README.md                 # This file
```

## Usage

### Prerequisites

- [Terraform](https://www.terraform.io/downloads.html) >= 1.0
- AWS CLI configured with appropriate credentials

### Deploying an Environment

1. Navigate to the desired environment directory:
   ```bash
   cd envs/dev
   ```

2. Initialize Terraform:
   ```bash
   terraform init
   ```

3. Review the execution plan:
   ```bash
   terraform plan
   ```

4. Apply the configuration:
   ```bash
   terraform apply
   ```

## Modules

| Module | Description |
|--------|-------------|
| `alb` | Application Load Balancer with listeners and target groups |
| `s3-frontend` | S3 bucket configured for static website hosting |
| `rds-postgres` | RDS PostgreSQL instance with security groups |
| `iam` | IAM roles, policies, and instance profiles |
| `eb-environment` | Elastic Beanstalk application and environment |
