# C2 — Web Gateway Pod Replacement Under Traffic

## Objective

Verify application availability and authenticated session
continuity during the replacement of a Web Gateway pod.

## Architecture

- Amazon EKS
- Application Load Balancer
- Argo Rollouts
- Kubernetes ReplicaSet
- PostgreSQL
- Redis
- Prometheus and Grafana
- CloudWatch Logs

## Test configuration

| Parameter | Value |
|---|---|
| Application | FrameFeed |
| Version | V1.0.1 |
| Gateway replicas | 2 |
| Target request rate | 5 RPS |
| Duration | 180 seconds |
| Target endpoint | /feed/all |
| Fault injection | One gateway pod deletion |
| Authentication | Single existing user session |

