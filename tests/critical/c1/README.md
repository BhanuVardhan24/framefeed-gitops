# C1 — Concurrent Upload Ownership

## Objective

Verify that concurrent media processing claimants cannot
simultaneously acquire ownership of the same upload.

## Architecture

- Amazon EKS
- EKS Pod Identity
- Amazon DynamoDB
- Conditional writes
- Expiring processing leases
- Python concurrent execution

## Test configuration

| Parameter | Value |
|---|---|
| Concurrent claimants | 10 |
| Rounds | 5 |
| Total attempts | 50 |
| Ownership lease | 360 seconds |
| Execution location | Existing EKS worker pod |

## Expected results

- Exactly one successful ownership claim per round.
- Nine conditional rejections per round.
- Five successful claims across five rounds.
- No unexpected errors.
- Stored owner matches the successful claimant.

## Actual results

| Metric | Result |
|---|---|
| Test date | Pending |
| Total attempts | Pending |
| Successful claims | Pending |
| Conditional rejections | Pending |
| Unexpected errors | Pending |
| Average latency | Pending |
| P95 latency | Pending |
| Maximum latency | Pending |
| Final result | Pending |

## Monitoring

- DynamoDB ConditionalCheckFailedRequests
- DynamoDB consumed capacity
- DynamoDB throttling
- Kubernetes worker CPU and memory

## Scope

This test verifies concurrent ownership acquisition against
the real DynamoDB table using independent execution threads.

End-to-end duplicate SQS delivery and media publication
are validated separately during C4.

## Cleanup

Remove the synthetic DynamoDB items belonging to the
recorded test run.