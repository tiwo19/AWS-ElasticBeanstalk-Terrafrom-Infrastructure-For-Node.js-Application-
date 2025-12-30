---
notion-id: 2d2ccf9a-16d8-8099-b881-eb8f676f2c96
---
## 1. Overview

This document describes the **production deployment architecture** for the application when hosted on AWS.

The goal is to provide a **repeatable, secure, and scalable setup** for deploying the React frontend, Node.js backend, and PostgreSQL database across multiple environments.

The architecture is designed to:

- Separate frontend and backend concerns
- Support multiple environments (dev / staging / prod)
- Enable predictable deployments and rollbacks
- Minimize operational risk as new features and apps are added

---

## 2. High-Level System Architecture

![[diagram-export-12-23-2025-5_27_44-AM.png]]

**High-Level Flow**

`Client (Browser)
   ↓
CloudFront (CDN)
   ↓
S3 (React Static Assets)
   ↓
API Requests (/api/*)
   ↓
Application Load Balancer (HTTPS)
   ↓
Elastic Beanstalk (Node.js / Express)
   ↓
PostgreSQL (RDS)
   ↓
S3 (Documents / Uploads)`

---

## 3. Component Responsibilities

**3.1 Frontend (React / Vite)**

**Hosting**

- Static assets built via Vite
- Stored in Amazon S3
- Served globally via CloudFront CDN

**Responsibilities**

- UI rendering and client-side routing
- Authentication state handling (cookie-based sessions)
- API communication with backend (`/api/*`)
- File uploads and downloads (via backend presigned URLs)

**Why this approach**

- Low cost
- High performance
- No server maintenance required for frontend

---

**3.2 Backend (Node.js / Express – Elastic Beanstalk)**

**Hosting**

- Deployed as a Node.js application on AWS Elastic Beanstalk
- Fronted by an Application Load Balancer (ALB)
- HTTPS termination via ACM certificates

**Responsibilities**

- Authentication and session management
- REST API for all application functionality
- Business logic (agreements, enforcement, AI, governance, fraud)
- Integration with external services (OpenAI, Stripe)
- Secure access to database and S3

**Why Elastic Beanstalk**

- Managed infrastructure
- Built-in scaling, health checks, and deployments
- Lower operational overhead than custom EC2 setups

---

**3.3 Database (PostgreSQL – Amazon RDS)**

**Hosting**

- Amazon RDS PostgreSQL
- One instance per environment (recommended)

**Responsibilities**

- Primary system of record
- Stores:
    - Users, roles, sessions
    - Parties, agreements, enforcement data
    - Audit logs and AI governance records
    - Fraud and compliance data

**Operational Notes**

- Automated backups enabled
- Storage and instance size adjusted per environment
- No direct public access (private networking)

---

**3.4 Object Storage (Amazon S3)**

**Usage**

- Document storage
- Evidence files
- Versioned uploads

**Access Model**

- Backend uses IAM role permissions
- Files downloaded via presigned URLs
- No public bucket access

**Benefits**

- High durability
- Low cost
- Scales independently of compute

---

## 4. Environment Separation

The system is designed to support **three isolated environments**:

Environment

Purpose

Notes

**dev**

Active development

Lower-cost resources

**staging**

Pre-production testing

Mirrors prod config

**prod**

Live environment

Stable, monitored

Each environment has:

- Separate Elastic Beanstalk environments
- Separate RDS databases
- Separate S3 buckets
- Independent configuration and secrets

This prevents cross-environment risk and enables safe testing.

---

## 5. Traffic Flow

1. User accesses the application URL
2. CloudFront serves frontend assets from S3
3. Browser sends API requests to `/api/*`
4. Requests hit the Application Load Balancer (HTTPS)
5. ALB forwards traffic to Elastic Beanstalk
6. Backend processes request and interacts with:
    - PostgreSQL (RDS)
    - S3 (documents)
    - External APIs
7. Response is returned to the client

---

## 6. External Dependencies

The application integrates with the following external services:

Service

Purpose

OpenAI

AI analysis, fraud detection, advisory features

Stripe

Payments and credit system

DNS Provider

Route 53 or external DNS

Email (future)

Notifications and alerts

All integrations are handled **server-side** via environment variables.

---

## 7. Security Considerations

- HTTPS enforced via ACM and ALB
- IAM roles used instead of static credentials
- Secrets managed via environment variables or AWS SSM
- No direct public access to RDS
- S3 access restricted to backend role

---

## 8. Assumptions & Constraints

- Application is deployed as a single backend service
- No background workers at this stage
- CI/CD pipelines will be added later
- Architecture favors simplicity and stability over premature optimization

---

## 9. Future Enhancements (Non-Blocking)

- CI/CD pipeline (GitHub Actions)
- Blue/Green or immutable deployments
- Redis or persistent session store
- Infrastructure as Code (Terraform)

---

**Status**

This architecture is **production-ready**, supports **ongoing deployments**, and allows new applications to be added with minimal friction.