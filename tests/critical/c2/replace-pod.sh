#!/usr/bin/env bash

set -euo pipefail

NAMESPACE="framefeed"
ROLLOUT="framefeed-web"
SELECTOR="app=framefeed-web"

export AWS_PROFILE=Framefeed
export AWS_REGION=ap-south-1
export AWS_PAGER=""

echo "======================================"
echo "C2 - Controlled Gateway Pod Replacement"
echo "======================================"

CONTEXT=$(kubectl config current-context)

if [[ "$CONTEXT" != "framefeed-mumbai" ]]; then
  echo "Unexpected Kubernetes context: $CONTEXT"
  exit 1
fi

ACCOUNT=$(aws sts get-caller-identity \
  --query Account \
  --output text)

if [[ "$ACCOUNT" != "873655192088" ]]; then
  echo "Unexpected AWS account"
  exit 1
fi

ROLLOUT_JSON=$(kubectl get rollout "$ROLLOUT" \
  -n "$NAMESPACE" \
  -o json)

STABLE_HASH=$(echo "$ROLLOUT_JSON" |
  jq -r '.status.stableRS // empty')

CURRENT_HASH=$(echo "$ROLLOUT_JSON" |
  jq -r '.status.currentPodHash // empty')

PHASE=$(echo "$ROLLOUT_JSON" |
  jq -r '.status.phase // empty')

if [[ -z "$STABLE_HASH" ]] ||
   [[ "$STABLE_HASH" != "$CURRENT_HASH" ]] ||
   [[ "$PHASE" != "Healthy" ]]; then

  echo "Rollout is not in a healthy stable state."
  exit 1

fi

POD_JSON=$(kubectl get pods \
  -n "$NAMESPACE" \
  -l "$SELECTOR" \
  -o json)

mapfile -t READY_PODS < <(
  echo "$POD_JSON" |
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

if [[ "${#READY_PODS[@]}" -ne 2 ]]; then
  echo "Expected exactly two ready gateway pods."
  echo "Found: ${#READY_PODS[@]}"
  exit 1
fi

VICTIM="${READY_PODS[0]}"
SURVIVOR="${READY_PODS[1]}"

OLD_IP=$(kubectl get pod "$VICTIM" \
  -n "$NAMESPACE" \
  -o jsonpath='{.status.podIP}')

TG_ARN=$(kubectl get targetgroupbindings \
  -n "$NAMESPACE" \
  -o json |
  jq -r '
    .items[]
    | select(
        .spec.serviceRef.name == "framefeed-web-stable"
      )
    | .spec.targetGroupARN
  ' |
  head -1)

if [[ -z "$TG_ARN" ]]; then
  echo "Stable target group not found."
  exit 1
fi

TARGETS=$(aws elbv2 describe-target-health \
  --target-group-arn "$TG_ARN" \
  --output json)

for POD in "${READY_PODS[@]}"
do

  IP=$(kubectl get pod "$POD" \
    -n "$NAMESPACE" \
    -o jsonpath='{.status.podIP}')

  if ! echo "$TARGETS" |
    jq -e --arg ip "$IP" '
      any(
        .TargetHealthDescriptions[];
        .Target.Id == $ip
        and .TargetHealth.State == "healthy"
      )
    ' >/dev/null
  then
    echo "Gateway target $IP is not healthy."
    exit 1
  fi

done

echo "Rollout state: $PHASE"
echo "Stable hash: $STABLE_HASH"
echo "Pod selected for deletion: $VICTIM"
echo "Original pod IP: $OLD_IP"
echo "Surviving pod: $SURVIVOR"

START_TIME=$(date +%s)

echo "FAULT_UTC=$(date -u +%FT%TZ)"
echo "FAULT_EPOCH=$START_TIME"

kubectl delete pod "$VICTIM" \
  -n "$NAMESPACE" \
  --wait=false

echo "Waiting for replacement..."

NEW_POD=""
NEW_IP=""

while true
do

  NOW=$(date +%s)
  ELAPSED=$((NOW - START_TIME))

  if (( ELAPSED > 180 )); then
    echo "Replacement readiness exceeded 180 seconds."
    exit 1
  fi

  PODS=$(kubectl get pods \
    -n "$NAMESPACE" \
    -l "$SELECTOR" \
    -o json)

  NEW_POD=$(echo "$PODS" |
    jq -r \
      --arg victim "$VICTIM" \
      --arg survivor "$SURVIVOR" \
      --arg hash "$STABLE_HASH" '
      .items[]
      | select(.metadata.name != $victim)
      | select(.metadata.name != $survivor)
      | select(.metadata.deletionTimestamp == null)
      | select(
          .metadata.labels["rollouts-pod-template-hash"]
          == $hash
        )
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
    READY_SECONDS=$((READY_TIME - START_TIME))

    NEW_IP=$(kubectl get pod "$NEW_POD" \
      -n "$NAMESPACE" \
      -o jsonpath='{.status.podIP}')

    echo "Replacement pod: $NEW_POD"
    echo "Replacement IP: $NEW_IP"
    echo "POD_READY_SECONDS=$READY_SECONDS"

    break
  fi

  echo "Waiting for Ready status: ${ELAPSED}s"

  sleep 2

done

echo "Waiting for healthy ALB registration..."

while true
do

  NOW=$(date +%s)
  ELAPSED=$((NOW - START_TIME))

  if (( ELAPSED > 240 )); then
    echo "ALB recovery exceeded 240 seconds."
    exit 1
  fi

  TARGETS=$(aws elbv2 describe-target-health \
    --target-group-arn "$TG_ARN" \
    --output json)

  STATE=$(echo "$TARGETS" |
    jq -r --arg ip "$NEW_IP" '
      .TargetHealthDescriptions[]
      | select(.Target.Id == $ip)
      | .TargetHealth.State
    ' |
    head -1)

  if [[ "$STATE" == "healthy" ]]; then
    HEALTHY_TIME=$(date +%s)
    HEALTHY_SECONDS=$((HEALTHY_TIME - START_TIME))
    break
  fi

  echo "Elapsed=${ELAPSED}s Target=${STATE:-unregistered}"

  sleep 3

done

echo
echo "======================================"
echo "C2 REPLACEMENT REPORT"
echo "======================================"

echo "Deleted pod: $VICTIM"
echo "Surviving pod: $SURVIVOR"
echo "Replacement pod: $NEW_POD"

echo "POD_READY_SECONDS=$READY_SECONDS"
echo "ALB_HEALTHY_SECONDS=$HEALTHY_SECONDS"

echo "ALB_RECOVERY_UTC=$(date -u +%FT%TZ)"

kubectl get pods \
  -n "$NAMESPACE" \
  -l "$SELECTOR" \
  -o wide

if (( READY_SECONDS <= 60 &&
      HEALTHY_SECONDS <= 120 )); then

  echo "Recovery target: PASS"

else

  echo "Recovery target: REVIEW"

fi