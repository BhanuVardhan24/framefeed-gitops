# C3 — Microservice Failure and Fault Isolation

## Objective

Validate that the failure of the Photos service does not
prevent users from accessing the All, Reels and Posts timelines.

## Architecture

- Amazon EKS
- AWS Application Load Balancer
- Independent Kubernetes Deployments
- Kubernetes Services
- CoreDNS
- PostgreSQL
- Redis
- Prometheus
- Grafana
- CloudWatch Logs

## Test configuration

| Parameter | Value |
|---|---|
| Application | FrameFeed |
| Version | V1.0.1 |
| Gateway replicas | 2 |
| Photos replicas | 1 |
| Reels replicas | 1 |
| Posts replicas | 1 |
| Target aggregate RPS | 2 |
| Duration | 180 seconds |
| Fault injection | Single Photos pod deletion |
| Authentication | Existing user session |

## Expected behavior

- Photos may become temporarily unavailable.
- Reels remains available.
- Posts remains available.
- Combined timeline remains available.
- Kubernetes automatically replaces the Photos pod.
- Existing authentication sessions remain valid.