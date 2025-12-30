# Production Deployment – ClientVaultHQ

This document explains how ClientVaultHQ is deployed, operated, and recovered in production. It is intentionally short and operational — designed so a new engineer can deploy, update, and recover the system reliably.

## Architecture Overview

- Summary: Node.js/Express backend on AWS Elastic Beanstalk; React frontend built with Vite and hosted on S3 + CloudFront. PostgreSQL (RDS) is the primary data store; S3 stores documents and uploads.
- Core Components: Elastic Beanstalk, RDS PostgreSQL, S3 (frontend & documents), IAM roles, CloudFront, CloudWatch.

## Environments & Naming

- Development: `clientvault-dev`
- Staging: `clientvault-staging`
- Production: `clientvault-prod`

Each environment uses separate AWS resources, Terraform state, and parameter paths.

## Deployment Flow (Production)

1. Merge code into `main`.
2. CI builds artifacts and creates a deployment package.
3. CI uploads the artifact to S3 and creates an Elastic Beanstalk application version.
4. Elastic Beanstalk performs a managed rolling deployment.
5. Health checks (ALB + EB) validate the deployment.

Rollback: Elastic Beanstalk will automatically rollback on failed health checks. Manual rollback: redeploy a previous EB application version.

## Quick Operational Commands

- Build frontend/backend locally:
  - `npm ci && npm run build` (frontend)
  - `npm ci` (backend)
- Package application (example):
  - create zip containing `dist`, `package.json`, `Procfile`, `.ebextensions/`
- Create EB version & update environment (example):
  - `aws s3 cp app-bundle.zip s3://<bucket>/deploys/app-bundle.zip`
  - `aws elasticbeanstalk create-application-version --application-name clientvault-app --version-label vYYYYmmdd-HHMMSS --source-bundle S3Bucket=<bucket>,S3Key=deploys/app-bundle.zip`
  - `aws elasticbeanstalk update-environment --environment-name clientvault-prod --version-label vYYYYmmdd-HHMMSS`

## Configuration & Secrets

- Environment variables are set in Elastic Beanstalk or referenced from SSM/Secrets Manager via Terraform.
- Never commit secrets to Git.
- Key variables: `DATABASE_URL`, `SESSION_SECRET`, `AWS_S3_BUCKET`, `NODE_ENV`.

## Database & Storage

- RDS PostgreSQL with automated backups and point-in-time recovery.
- S3 for static assets and documents; server-side encryption enabled. Access via IAM roles.

## Monitoring & Logs

- Application logs are in CloudWatch Logs. Use CloudWatch Metrics + EB health dashboard for monitoring.
- Recommended alarms: CPU, memory, error (5xx) rate, and high latency.

## How to Publish Updates

1. Merge changes to `main` (or open PR and merge via guards).
2. CI runs tests and deploys; verify health dashboard and smoke endpoints (`/api/health`).
3. If issues appear, rollback using EB console or redeploy previous version.

Emergency manual deploy:

```
eb init --region <region> --platform node.js
eb deploy clientvault-prod
```

## Domains & SSL

- Use ACM certificates attached to CloudFront or the EB load balancer.
- DNS is configured in Route 53 or external provider pointing to CloudFront/ALB.

## Rollback & Recovery

- Application: use Elastic Beanstalk version rollback or redeploy a previous version.
- Database: restore from snapshot or use point-in-time recovery; recover to separate instance for verification.
- Infrastructure: reproduce from Terraform; keep remote state backups and tight access control.

## Ownership & Runbook (Short)

- Primary owner: [add name/contact]
- On-call: [add escalation/contact]

Incident triage:
1. Check EB health dashboard and recent events.
2. Inspect CloudWatch Logs for errors and `eb logs` for instance logs.
3. If deployment-related, rollback to previous EB version.

## Files & Locations

- Operational doc: `README-production.md` (this file)
- Terraform infra: `Infra/` (remote state recommended)
- CI: `.github/workflows/deploy.yml` (or CI pipeline location)

## Next Steps

- Add contact names and on-call rotation.
- Add simple smoke tests in CI to validate `/api/health` after each deploy.
- Document any manual steps for database migrations if required.

---

Short, practical, and operational — ready to be handed off to an engineer.
