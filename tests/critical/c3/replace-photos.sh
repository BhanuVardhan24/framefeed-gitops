#!/usr/bin/env bash

set -euo pipefail

NAMESPACE="framefeed"
DEPLOYMENT="framefeed-photos"
SELECTOR="app=framefeed-photos"

export AWS_PROFILE=Framefeed
export AWS_REGION=ap-south-1
export AWS_PAGER=""

echo "=========================================="
echo "C3 - PHOTOS SERVICE FAILURE"
echo "=========================================="

CONTEXT=$(kubectl config current-context)

if [[ "$CONTEXT" != "framefeed-mumbai" ]]; then
  echo "Unexpected Kubernetes context"
  exit 1
fi

ACCOUNT=$(aws sts get-caller-identity \
  --query Account \
  --output text)

if [[ "$ACCOUNT" != "873655192088" ]]; then
  echo "Unexpected AWS account"
  exit 1
fi

for APP in photos reels posts worker
do

  READY=$(kubectl get deployment "framefeed-$APP" \
    -n "$NAMESPACE" \
    -o jsonpath='{.status.readyReplicas}')

  if [[ -z "$READY" ]] || (( READY < 1 )); then
    echo "Unhealthy deployment: framefeed-$APP"
    exit 1
  fi

done

WEB_READY=$(kubectl get rollout framefeed-web \
  -n "$NAMESPACE" \
  -o jsonpath='{.status.readyReplicas}')

if [[ -z "$WEB_READY" ]] || (( WEB_READY < 2 )); then
  echo "Insufficient ready gateway replicas"
  exit 1
fi

PHOTOS_DESIRED=$(kubectl get deployment "$DEPLOYMENT" \
  -n "$NAMESPACE" \
  -o jsonpath='{.spec.replicas}')

if [[ "$PHOTOS_DESIRED" != "1" ]]; then
  echo "C3 expects exactly one Photos replica."
  exit 1
fi

PODS_JSON=$(kubectl get pods \
  -n "$NAMESPACE" \
  -l "$SELECTOR" \
  -o json)

mapfile -t READY_PODS < <(
  echo "$PODS_JSON" |
  jq -r '
    .items[]
    | select(.metadata.deletionTimestamp == null)
    | select(.status.phase == "Running")
    | select(
        any(
          .status.conditions[]?;
          .type == "Ready" and .status == "True"
        )
      )
    | .metadata.name
  '
)

if [[ "${#READY_PODS[@]}" -ne 1 ]]; then
  echo "Expected exactly one Ready Photos pod."
  exit 1
fi

VICTIM="${READY_PODS[0]}"

if [[ "$VICTIM" != framefeed-photos-* ]]; then
  echo "Unexpected pod selected"
  exit 1
fi

OLD_IP=$(kubectl get pod "$VICTIM" \
  -n "$NAMESPACE" \
  -o jsonpath='{.status.podIP}')

echo "Selected Photos pod: $VICTIM"
echo "Original IP: $OLD_IP"

echo
echo "===== BEFORE FAILURE ====="

kubectl get pods -n "$NAMESPACE" -o wide

START=$(date +%s)

echo "FAULT_UTC=$(date -u +%FT%TZ)"
echo "FAULT_EPOCH=$START"

kubectl delete pod "$VICTIM" \
  -n "$NAMESPACE" \
  --wait=false

echo
echo "Waiting for replacement Photos pod..."

while true
do

  NOW=$(date +%s)

  ELAPSED=$((NOW - START))

  if (( ELAPSED > 180 )); then
    echo "Recovery exceeded 180 seconds."
    exit 1
  fi

  NEW_POD=$(kubectl get pods \
    -n "$NAMESPACE" \
    -l "$SELECTOR" \
    -o json |
    jq -r --arg victim "$VICTIM" '
      .items[]
      | select(.metadata.name != $victim)
      | select(.metadata.deletionTimestamp == null)
      | select(.status.phase == "Running")
      | select(
          any(
            .status.conditions[]?;
            .type == "Ready" and .status == "True"
          )
        )
      | .metadata.name
    ' |
    head -1)

  if [[ -n "$NEW_POD" ]]; then
    READY_TIME=$(date +%s)

    READY_SECONDS=$((READY_TIME - START))

    NEW_IP=$(kubectl get pod "$NEW_POD" \
      -n "$NAMESPACE" \
      -o jsonpath='{.status.podIP}')

    break
  fi

  echo "Waiting for readiness: ${ELAPSED}s"

  sleep 1

done

echo "Replacement pod: $NEW_POD"
echo "Replacement IP: $NEW_IP"
echo "POD_READY_SECONDS=$READY_SECONDS"

echo "Waiting for Photos Service endpoint..."

while true
do

  NOW=$(date +%s)

  ELAPSED=$((NOW - START))

  if (( ELAPSED > 180 )); then
    echo "Service endpoint recovery exceeded 180 seconds."
    exit 1
  fi

  if kubectl get endpointslices \
    -n "$NAMESPACE" \
    -l kubernetes.io/service-name=photos \
    -o json |
    jq -e --arg ip "$NEW_IP" '
      any(
        .items[].endpoints[]?;
        .conditions.ready == true
        and (.addresses | index($ip) != null)
      )
    ' >/dev/null
  then
    ENDPOINT_TIME=$(date +%s)

    ENDPOINT_SECONDS=$((ENDPOINT_TIME - START))

    break
  fi

  sleep 1

done

echo
echo "=========================================="
echo "C3 RECOVERY REPORT"
echo "=========================================="

echo "Deleted pod: $VICTIM"
echo "Replacement pod: $NEW_POD"
echo "Original IP: $OLD_IP"
echo "Replacement IP: $NEW_IP"

echo "POD_READY_SECONDS=$READY_SECONDS"
echo "SERVICE_READY_SECONDS=$ENDPOINT_SECONDS"

echo "RECOVERY_UTC=$(date -u +%FT%TZ)"

echo
echo "===== AFTER RECOVERY ====="

kubectl get pods -n "$NAMESPACE" -o wide

kubectl get deployment "$DEPLOYMENT" \
  -n "$NAMESPACE"

if (( ENDPOINT_SECONDS <= 60 )); then
  echo "Recovery target: PASS"
else
  echo "Recovery target: REVIEW"
fi