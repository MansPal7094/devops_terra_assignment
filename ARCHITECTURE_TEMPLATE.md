# Architecture Document

---

## Issues Identified

### Security Issues

1. RDS database is publicly accessible, anyone on internet can try to connect to it.
2. Security group allows all traffic from everywhere (0.0.0.0/0 on all ports).
3. Database password is hardcoded in environment variables visible in AWS console.
4. IAM policies have wildcard permissions (s3:, rds:* on Resource "*").
5. S3 bucket policy allows Principal "*" which is too open.
6. ALB only uses HTTP, no HTTPS configured.

### Reliability Issues

1. Database is single-AZ only. If AZ goes down, everything goes down.
2. No automated backups configured (backup_retention_period = 0).
3. No deletion protection on RDS can accidentally delete the database.
4. skip_final_snapshot is enabled no recovery point if someone deletes DB.
5. S3 versioning is disabled cant recover deleted files.
6. force_destroy is enabled on S3 bucket risky.

### Cost Issues

1. RDS instance is way too big db.r5.2xlarge costs around $580/month, we dont need that much.
2. ECS tasks are over-provisioned, 3 tasks with 4 vCPU and 16GB each is overkill.
3. Using gp2 storage instead of gp3. gp3 is cheaper and faster.

### Operational Issues

1. Performance Insights is disabled. We cant see whats happening in database.
2. Container Insights not enabled and no visibility into ECS metrics.
3. No log retention policy. logs will keep growing forever.
4. No CloudWatch alarms configured. Team finds out about issues from customers
5. CI/CD pipeline does terraform apply without plan first.

---

## Issues Fixed

### Fix 1: Make Database Private

**File:** `terraform/database.tf`

**Problem:** Database was set to publicly_accessible = true. This means anyone on the internet could try to connect to our database which is a big security risk.

**Solution:** Changed publicly_accessible to false. Now database is only accessible from within VPC.

**Trade-offs:** None really, this is just more secure.

---

### Fix 2: Enable Backups

**File:** `terraform/database.tf`

**Problem:** backup_retention_period was 0. If something goes wrong with data, we have no way to recover.

**Solution:** Set backup_retention_period = 7. Now we have 7 days of automated backups.

**Trade-offs:** Some extra storage cost but worth it for disaster recovery.

---

### Fix 3: Enable Multi-AZ

**File:** `terraform/database.tf`

**Problem:** multi_az was false. Database was running in single AZ so if that AZ has issues, the whole thing goes down. This probably caused the 2 hour outage mentioned in the readme.

**Solution:** Set multi_az = true. Now theres a standby replica that takes over automatically.

**Trade-offs:** Doubles the RDS cost but we get automatic failover.

---

### Fix 4: Fix Security Group

**File:** `terraform/main.tf`

**Problem:** Security group was allowing all traffic from 0.0.0.0/0 with protocol -1 (meaning all protocols). Basically no network security at all.

**Solution:** Changed it to only allow HTTP (80), HTTPS (443) from internet and port 8080 from within VPC.

**Trade-offs:** None, this is how it should be.

---

### Fix 5: Enable Performance Insights

**File:** `terraform/database.tf`

**Problem:** performance_insights_enabled was false. During the DB connection incident, team had no way to see what was happening.

**Solution:** Set performance_insights_enabled = true with 7 day retention.

**Trade-offs:** Free for 7 days retention so no extra cost.

---

### Fix 6: Enable S3 Versioning

**File:** `terraform/storage.tf`

**Problem:** Versioning was disabled and force_destroy was true. If someone deletes a file by mistake, its gone forever.

**Solution:** Enabled versioning and set force_destroy = false.

**Trade-offs:** Uses more storage for versions but we can recover deleted files.

---

### Fix 7: Right-size RDS

**File:** `terraform/database.tf`

**Problem:** Instance was db.r5.2xlarge (8 vCPU, 64GB RAM) which is massive overkill for storing classification metadata. Costs around $580/month.

**Solution:** Changed to db.r5.large (2 vCPU, 16GB). Still plenty for this workload.

**Trade-offs:** Less capacity but saves around $435/month.

---

### Fix 8: Right-size ECS Tasks

**File:** `terraform/ecs.tf`

**Problem:** Tasks had 4 vCPU and 16GB memory each. For an API that mostly stores metadata and proxies to S3, this is way too much.

**Solution:** Reduced to 2 vCPU and 4GB memory per task.

**Trade-offs:** Less headroom but should be monitored.

---

### Fix 9: Enable Container Insights

**File:** `terraform/ecs.tf`

**Problem:** No visibility into container CPU, memory usage etc.

**Solution:** Added containerInsights = enabled to ECS cluster settings.

**Trade-offs:** Small cost for monitoring but gives us visibility.

---

### Fix 10: Add Log Retention

**File:** `terraform/ecs.tf`

**Problem:** No retention policy so logs keep growing forever.

**Solution:** Set retention_in_days = 30.

**Trade-offs:** Lose logs older than 30 days but keeps costs down.

---

### Fix 11: Deletion Protection and gp3

**File:** `terraform/database.tf`

**Problem:** deletion_protection was false and using gp2 storage.

**Solution:** Enabled deletion protection and switched to gp3 (cheaper and better performance).

**Trade-offs:** Need to disable protection before intentional deletion.

---

## Prioritization Rationale

I fixed these issues first because:

- **Security first**: Public database and open security groups are the biggest risks. Someone could be trying to access them right now.
- **Data protection**: No backups means any data loss is permanent. Cant afford that.
- **Visibility**: Performance Insights and Container Insights help us see problems before customers report them. Would have helped during the DB connection incident.
- **Cost savings**: Right-sizing saves around $500/month with minimal risk. Easy win.
- **Quick fixes**: Most of these are one-line changes with big impact.

---

## CI/CD Improvements

Current pipeline has these problems:

- Deploys on push to main AND develop so develop branch goes straight to production.
- Uses "latest" tag for images cant rollback to specific version.
- Does terraform apply -auto-approve without plan first, this is not ideal deployment.
- No vulnerability scanning on docker images.
- No linter checks for code quality.
- No unit tests or integration tests running.
- No separation between staging and production.
- Old action versions (v1, v2) which might have security issues.

### Recommended Pipeline Structure

**CI Pipeline (runs on every commit to any branch):**

1. Run linter checks (eslint, pylint etc)
2. Run unit tests
3. Run integration tests
4. Build docker image
5. Run vulnerability scan on image (trivy, snyk, etc.)
6. Push image to central registry (ECR or Harbor) with commit SHA as tag.

**CD Pipeline:**

For staging (main branch):
- Pull image from registry using commit SHA tag
- Deploy to staging environment using Helm
- Run smoke tests

For production (tag release only):
- Create release tag from main branch (v1.0.0, v1.1.0 etc)
- Pull the tested image from registry
- Deploy to production using Helm with the release tag
- Helm makes rollback easy if something goes wrong

### Branch and Tag Strategy

- **Feature branches** - developers work here, CI runs on every push
- **main branch** - merges trigger staging deployment, image tagged with commit SHA
- **Release tags** (v1.0.0) - only way to deploy to production, created from main

This way production only gets tested code that passed through staging first.

### Image Tagging

- Feature branch: `image:feature-abc123`
- Main branch (staging): `image:main-abc123` or `image:staging-abc123`
- Production release: `image:v1.0.0`

Never use "latest" tag - cant track what version is running.

### Why Helm

- Easy to deploy with `helm upgrade`
- Easy to rollback with `helm rollback`
- Can manage different configs for staging vs production
- Version controlled deployments

---

## Monitoring Strategy

For the database connection issue, these metrics should be monitored:

- **DatabaseConnections** - alert if getting close to max_connections limit
- **CPUUtilization** on RDS - alert if over 70%
- **FreeStorageSpace** - alert if running low
- **ECS CPUUtilization and MemoryUtilization** - alert if over 70%
- **ALB 5xx errors** - alert if seeing too many errors
- **TargetResponseTime** - alert if responses are slow

With Performance Insights enabled now, we can see active queries and wait events which would have shown the connection problem immediately.

Container Insights gives us ECS level metrics like task count, CPU, memory per container.

### Centralized Dashboard with Grafana

Right now metrics are scattered across different AWS consoles (RDS, ECS, CloudWatch). Should set up Grafana as single dashboard for everything.

**Why Grafana:**
- One place to see all metrics - RDS, ECS, ALB, application logs
- Can pull data from CloudWatch, Prometheus, and other sources
- Easy to create custom dashboards for different teams
- Better alerting with PagerDuty, Slack integration
- Open source and widely used

**Recommended Setup:**
- Deploy Grafana on ECS or use managed Grafana (AWS has this now)
- Connect CloudWatch as data source for AWS metrics
- Add Prometheus for application metrics if needed
- Create dashboards for: Database health, ECS cluster health, Application performance, Business metrics

**Key Dashboards to Build:**
- Overview dashboard - quick health check of everything
- Database dashboard - connections, CPU, slow queries, storage
- ECS dashboard - task count, CPU, memory, restarts
- ALB dashboard - request rate, error rate, latency percentiles
- On-call dashboard - only critical alerts for whoever is on call

This would have helped during the DB connection incident - team could have seen connections spiking on one dashboard instead of digging through CloudWatch.

---

## Security Remediation

Most critical issues in order:

1. **Public RDS** - Fixed. Was exposing database to internet.
2. **Open security group** - Fixed. Was allowing all traffic.
3. **Plaintext password** - Not fixed. Should use Secrets Manager instead of env vars.
4. **IAM wildcards** - Not fixed. Should scope to specific bucket and remove rds:*.
5. **S3 bucket policy** - Not fixed. Principal "*" is too open.
6. **No HTTPS** - Not fixed. Need ACM certificate and HTTPS listener.

Missing controls:
- S3 encryption at rest
- HTTPS for ALB
- Secrets Manager for passwords
- WAF for application protection

---

## Trade-offs and Assumptions

### Assumptions

- VPC is already set up properly with NAT gateway for private subnets
- Application handles database connection pooling
- Traffic is not super high so right-sized instances should be fine
- Team can access AWS console to view Performance Insights

### Trade-offs

- Multi-AZ doubles RDS cost but gives us failover
- Smaller instances save money but less headroom
- 30 day log retention means older logs are gone

### Remaining Risks

- Password still in environment variable (should use Secrets Manager)
- No HTTPS (traffic is unencrypted)
- IAM policies still have wildcards
- No auto-scaling
- Terraform state is local not remote

### Would do with more time

- Set up Secrets Manager for database password
- Add HTTPS with ACM certificate
- Tighten up IAM policies
- Add CloudWatch alarms
- Set up auto-scaling for ECS
- Move Terraform state to S3 with DynamoDB locking
- Improve CI/CD pipeline
