
---

# Architecture Decision Records (ADR)

This document records key **deployment and infrastructure decisions** made for the application, including the rationale behind each choice and the alternatives considered.

The goal is to ensure decisions are **explicit, repeatable, and easy to revisit** as the system evolves.

---

## ADR-001: Frontend Hosting Strategy

**Decision:** Host React frontend on **S3 + CloudFront**, not Elastic Beanstalk

### Context

The frontend is a React application built with Vite and produces static assets (HTML, JS, CSS). It does not require server-side rendering or backend compute.

### Options Considered

1. Deploy React alongside backend on Elastic Beanstalk
    
2. Deploy React as static assets on S3 and serve via CloudFront
    

### Decision

We chose **S3 + CloudFront**.

### Rationale

- React is a static build artifact and does not require compute
    
- CloudFront provides global CDN caching and faster page loads
    
- S3 + CloudFront is significantly cheaper than running EC2 instances
    
- Frontend and backend deployments can be decoupled
    
- Reduced operational complexity (no servers to patch or scale)
    

### Consequences

- Frontend deployments are simple uploads
    
- Backend scaling does not affect frontend availability
    
- API requests are routed separately through ALB
    

---

## ADR-002: Backend Deployment Platform

**Decision:** Use **AWS Elastic Beanstalk** for Node.js backend

### Context

The backend is a Node.js / Express application with session handling, integrations, and database access.

### Options Considered

1. Custom EC2 + manual configuration
    
2. ECS / EKS
    
3. Elastic Beanstalk
    

### Decision

We chose **Elastic Beanstalk**.

### Rationale

- Managed platform reduces operational overhead
    
- Built-in health checks, deployments, and scaling
    
- Supports Node.js natively
    
- Faster onboarding for new environments
    
- Appropriate complexity for current scale
    

### Consequences

- Less infrastructure control than raw EC2
    
- Faster delivery and lower maintenance burden
    
- Easy migration path to ECS/EKS if needed later
    

---

## ADR-003: Deployment Strategy

**Decision:** Use **Rolling Deployments** (initially)

### Context

Deployments should be safe, predictable, and easy to rollback without introducing unnecessary complexity.

### Options Considered

1. Rolling deployments
    
2. Immutable deployments
    
3. Blue/Green deployments
    

### Decision

We chose **Rolling Deployments**.

### Rationale

- Simpler operational model
    
- Lower cost (no duplicate environment required)
    
- Suitable for early-stage traffic levels
    
- Supported natively by Elastic Beanstalk
    
- Faster deployments with acceptable risk profile
    

### Consequences

- Brief mixed-version window during deployment
    
- Can upgrade to Immutable or Blue/Green as traffic grows
    

---

## ADR-004: Load Balancer Management

**Decision:** Use **Elastic Beanstalk–managed Application Load Balancer**

### Context

The backend requires HTTPS termination, routing, and health checks.

### Options Considered

1. Custom ALB managed manually
    
2. Elastic Beanstalk–managed ALB
    

### Decision

We chose **EB-managed ALB**.

### Rationale

- Automatic integration with EB environments
    
- Simplified configuration and lifecycle management
    
- Easier certificate attachment via ACM
    
- Reduced risk of misconfiguration
    

### Consequences

- Less customization flexibility
    
- Faster setup and fewer moving parts
    
- Custom ALB can be introduced later if needed
    

---

## ADR-005: Secrets Management Strategy

**Decision:** Use **Elastic Beanstalk environment variables initially**, with path to **AWS SSM Parameter Store**

### Context

The application requires secrets such as database credentials, API keys, and service tokens.

### Options Considered

1. Environment variables in Elastic Beanstalk
    
2. AWS SSM Parameter Store / Secrets Manager
    

### Decision

We chose **EB environment variables initially**.

### Rationale

- Simple and fast to configure
    
- Supported natively by Elastic Beanstalk
    
- Suitable for early production stages
    
- Lower setup overhead during migration phase
    

### Consequences

- Secrets stored in EB environment config
    
- Migration to SSM or Secrets Manager recommended as system matures
    
- IAM roles already support future transition
    

---

## ADR-006: Database Hosting

**Decision:** Use **Amazon RDS PostgreSQL**

### Context

The application relies heavily on relational data with complex relationships and transactions.

### Options Considered

1. Self-hosted PostgreSQL on EC2
    
2. Amazon RDS PostgreSQL
    
3. Serverless databases
    

### Decision

We chose **Amazon RDS PostgreSQL**.

### Rationale

- Managed backups and maintenance
    
- High reliability and durability
    
- Familiar SQL semantics
    
- Strong support for transactional workloads
    

### Consequences

- Slightly higher cost than self-managed
    
- Reduced operational burden
    
- Clear scaling path (vertical and read replicas)
    

---

## ADR-007: Object Storage Strategy

**Decision:** Use **Amazon S3 for document storage**

### Context

The application handles document uploads, versioning, and downloads.

### Decision

We chose **Amazon S3 with presigned URLs**.

### Rationale

- High durability and scalability
    
- Secure access via IAM and presigned URLs
    
- Cost-effective for large volumes of files
    
- Decouples file storage from compute
    

### Consequences

- Backend mediates access
    
- No direct public access to buckets
    
- Easy lifecycle and retention management
    

---

## Status

All decisions are **approved for current phase** and may be revisited as traffic, compliance, or scaling requirements evolve.

---

### Summary

These decisions prioritize:

- Stability over premature complexity
    
- Clear separation of concerns
    
- Cost efficiency
    
- Ease of ongoing deployments
    

---
