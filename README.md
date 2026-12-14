# FrameFeed GitOps

Infrastructure and deployment repository for FrameFeed.

## Responsibilities

- Terraform infrastructure provisioning
- AWS networking
- Container registry
- Amazon EKS
- Database and caching infrastructure
- Storage and asynchronous messaging
- IAM policies and roles
- Helm application charts
- Argo CD applications
- Argo Rollouts
- Monitoring and alerting

## Infrastructure Structure

| Directory | Responsibility |
|---|---|
| infra/bootstrap | Terraform remote state |
| infra/registry | ECR repositories |
| infra/network | VPC and networking |
| infra/cluster | EKS and worker nodes |
| infra/data | RDS, Redis, S3, DynamoDB and SQS |
| infra/iam | IAM and identity integration |
| infra/observability | Monitoring infrastructure |
| charts | Helm application charts |
| environments | Environment-specific values |
| argocd | GitOps applications |
| monitoring | Dashboards and alert rules |

## Deployment Workflow

1. Application CI publishes a container image.
2. The immutable image digest is recorded.
3. A promotion branch is created.
4. The deployment image digest is updated.
5. A pull request is reviewed and merged manually.
6. Argo CD synchronizes the desired state.
7. Argo Rollouts performs progressive delivery.
8. Metrics are verified before promotion.

## Security

- No plaintext credentials in Git
- No Terraform state in Git
- AWS Secrets Manager integration
- External Secrets Operator
- GitHub Actions OIDC authentication
- Manual image promotion

## Current Status

Repository foundation.