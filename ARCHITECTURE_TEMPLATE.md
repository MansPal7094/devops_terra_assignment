# Architecture Document Template

Use this template as a starting point for your `ARCHITECTURE.md` submission.

---

## Issues Identified

List all issues you found in the existing infrastructure, organized by category.

### Security Issues

1. [Issue description]
2. ...

### Reliability Issues

1. [Issue description]
2. ...

### Cost Issues

1. [Issue description]
2. ...

### Operational Issues

1. [Issue description]
2. ...

---

## Issues Fixed

For each issue you fixed, explain:

- **What:** The problem
- **Why:** Why it's important to fix
- **How:** Your solution

### Fix 1: [Title]

**File:** `terraform/[filename].tf`

**Problem:** [Description]

**Solution:** [Description]

**Trade-offs:** [Any trade-offs or considerations]

---

## Prioritization Rationale

Explain why you chose to fix the issues you did. Consider:

- Impact on security
- Impact on reliability
- Effort required
- Dependencies between fixes

---

## CI/CD Improvements

The existing pipeline in `.github/workflows/deploy.yml` has several issues. Describe:

- What problems exist in the current pipeline
- How you would fix them
- What a healthy deployment pipeline should look like

---

## Monitoring Strategy

Given the incident where the database ran out of connections:

- What metrics should be monitored?
- What alerts should be configured?
- How would you improve observability?

---

## Security Remediation

Based on your review:

- What are the most critical security issues?
- What's your recommended remediation order?
- What security controls are missing?

---

## Trade-offs and Assumptions

Document any:

- Assumptions you made
- Trade-offs in your solutions
- Risks that remain
- Items you'd address with more time
