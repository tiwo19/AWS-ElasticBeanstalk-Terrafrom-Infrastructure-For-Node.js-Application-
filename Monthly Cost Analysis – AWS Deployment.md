
### Overview

This document provides an **estimated monthly cost** for running the application on AWS.  
All figures are **estimates**, based on conservative assumptions and standard AWS on-demand pricing.

Costs are presented for **Low, Medium, and High traffic profiles** to support budgeting, forecasting, and scaling decisions.  

All estimates use **on-demand pricing** and conservative assumptions.

> **Important:** These are planning estimates, not billing guarantees. Actual costs depend on real usage patterns.

---
## Pricing Assumptions

|Item|Assumption|
|---|---|
|Region|us-east-1 (or equivalent)|
|Billing model|On-demand|
|Month length|730 hours|
|Availability|Multi-AZ where applicable|
|Frontend|CDN-backed static hosting|
|Backend|Auto-scaled Elastic Beanstalk|
|Database|Amazon RDS PostgreSQL|

# Production Environment – Cost by Traffic Profile

## Compute – Elastic Beanstalk / EC2

| Traffic Level | Instance Type | Instance Count   | Estimated Monthly Cost | Instance/Per Hour |
| ------------- | ------------- | ---------------- | ---------------------- | ----------------- |
| Low           | t3.medium     | 1                | ~$30                   | 0.0416/Hour       |
| Medium        | t3.medium     | 2 (HA)           | ~$60                   | 0.0416/Hour       |
| High          | t3.large      | 4 (Auto-Scaling) | ~$240                  | 0.0832/Hour       |

### Recommendation

- **Low traffic:** Single instance acceptable for early usage
    
- **Medium traffic:** Minimum HA baseline
    
- **High traffic:** Scale out horizontally; avoid vertical-only scaling

## Load Balancer (Application Load Balancer)

|Traffic Level|Estimated Monthly Cost|
|---|---|
|Low|~$16|
|Medium|~$18|
|High|~$25–30|

P.S-ALB cost is mostly fixed, with traffic-based charges driven by request volume. Even at high traffic, ALB cost remains a small and predictable portion of total infrastructure spend.
### Recommendation

- Cost grows primarily with request count and LCU usage
    
- Minimal optimization required; ALB is cost-efficient at scale

## Database – RDS PostgreSQL

| Traffic Level | Instance Type | Storage               | Estimated Monthly Cost | Backup Storage |
| ------------- | ------------- | --------------------- | ---------------------- | -------------- |
| Low           | db.t3.medium  | 100 GB                | ~$66                   | 100 GB         |
| Medium        | db.t3.large   | 150 GB                | ~$110                  | 100 GB         |
| High          | db.m6g.large  | 300 GB + Read Replica | ~$300–350              | 100 GB         |
### Recommendation

- **Medium traffic:** Upgrade instance size before adding replicas
    
- **High traffic:** Introduce read replicas and performance tuning
    
- Enable automated backups and monitoring early
## Object Storage – Amazon S3

|Traffic Level|Estimated Storage|Estimated Monthly Cost|
|---|---|---|
|Low|50–100 GB|~$2–5|
|Medium|200–500 GB|~$10–15|
|High|1–2 TB|~$25–50|

### Recommendation

- Use lifecycle policies to move old documents to cheaper storage
    
- Storage costs are predictable and low-risk
-
## CloudWatch (Logs & Metrics)

|Traffic Level|Estimated Monthly Cost|
|---|---|
|Low|~$5|
|Medium|~$10–15|
|High|~$30–50|

### Recommendation

- Set log retention limits (e.g., 14–30 days)
    
- Avoid verbose debug logs in production
## Data Transfer & CDN (CloudFront)

|Traffic Level|Estimated Monthly Cost|
|---|---|
|Low|~$10–15|
|Medium|~$30–50|
|High|~$100–150|

### Recommendation

- CDN significantly reduces backend load
    
- Most cost growth comes from outbound internet traffic
    
- Monitor CloudFront cache hit ratio
# Total Estimated Monthly Cost – Production

|Traffic Level|Estimated Monthly Cost|
|---|---|
|**Low**|**$120 – $150**|
|**Medium**|**$250 – $320**|
|**High**|**$700 – $900**|
# Non-Production Environments (Dev + Staging)

|Environment|Estimated Monthly Cost|
|---|---|
|Development|~$40–60|
|Staging|~$60–80|
|**Total Non-Prod**|**~$100–140**|

---

# Grand Total (All Environments)

|Traffic Level|Estimated Monthly Cost|
|---|---|
|Low|~$220–290|
|Medium|~$350–460|
|High|~$800–1,040|
## Cost Optimization Recommendations (Enterprise)

### Short-Term (Immediate)

- Enable **AWS Budgets** with alerts
    
- Set CloudWatch log retention limits
    
- Right-size dev and staging resources
    

### Mid-Term

- Purchase **Reserved Instances** for RDS and EC2 (30–40% savings)
    
- Introduce read replicas instead of vertical DB scaling
    
- Use CloudFront aggressively for static and API caching where possible
    

### Long-Term

- Evaluate Graviton instances (m6g) for cost-performance gains
    
- Implement autoscaling policies based on real metrics
    
- Consider tiered storage for historical documents
    

---

## Financial Risk & Predictability

- **Primary cost drivers:** Compute and database
    
- **Most predictable:** S3 and CloudFront
    
- **Highest variance:** Data transfer at high traffic
    

The architecture is designed to **scale linearly**, avoiding sudden cost spikes.

---

## Conclusion

This deployment model provides:

- Predictable baseline costs
    
- Clear scaling paths
    
- Strong cost controls
    
- Enterprise-grade visibility
    

The system can safely support growth from **early adoption to high-volume usage** without architectural changes.