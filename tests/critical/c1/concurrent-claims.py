import json
import os
import statistics
import threading
import time
import uuid
from concurrent.futures import ThreadPoolExecutor
from datetime import UTC, datetime

import boto3
from botocore.config import Config
from botocore.exceptions import BotoCoreError, ClientError

REGION = "ap-south-1"

EXPECTED_ACCOUNT = "873655192088"

EXPECTED_TABLE = "framefeed-uploads"

TABLE_NAME = os.environ["UPLOAD_TABLE"]

CONCURRENCY = 10

ROUNDS = 5

LEASE_SECONDS = 360

RUN_ID = uuid.uuid4().hex[:12]


# ==========================================================
# Verify execution environment
# ==========================================================

if TABLE_NAME != EXPECTED_TABLE:
    raise RuntimeError("Unexpected DynamoDB table")


identity = boto3.client(
    "sts",
    region_name=REGION,
).get_caller_identity()


if identity["Account"] != EXPECTED_ACCOUNT:
    raise RuntimeError("Unexpected AWS account")


if "assumed-role/framefeed-worker-role/" not in identity["Arn"]:
    raise RuntimeError("Unexpected worker IAM role")


# ==========================================================
# DynamoDB client
# ==========================================================

client = boto3.client(
    "dynamodb",
    region_name=REGION,
    config=Config(
        max_pool_connections=20,
        connect_timeout=5,
        read_timeout=10,
        retries={
            "mode": "standard",
            "total_max_attempts": 3,
        },
    ),
)


# ==========================================================
# Concurrent ownership claim
# ==========================================================


def claim_upload(
    worker_number,
    upload_id,
    source_version,
    barrier,
):
    owner = f"worker-{worker_number:02d}-{uuid.uuid4().hex[:8]}"

    barrier.wait(timeout=30)

    started = time.perf_counter()

    now = int(time.time())

    try:
        response = client.update_item(
            TableName=TABLE_NAME,
            Key={
                "upload_id": {
                    "S": upload_id,
                }
            },
            UpdateExpression=(
                "SET holder=:o, lease_end=:t, source_version=:v, phase=:p"
            ),
            ConditionExpression=(
                "attribute_not_exists(upload_id) "
                "OR (source_version=:v "
                "AND lease_end < :n "
                "AND phase <> :done)"
            ),
            ExpressionAttributeValues={
                ":o": {
                    "S": owner,
                },
                ":t": {
                    "N": str(now + LEASE_SECONDS),
                },
                ":n": {
                    "N": str(now),
                },
                ":v": {
                    "S": source_version,
                },
                ":p": {
                    "S": "WORKING",
                },
                ":done": {
                    "S": "READY",
                },
            },
            ReturnValues="ALL_NEW",
        )

        elapsed = (time.perf_counter() - started) * 1000

        return {
            "worker": owner,
            "result": "ACQUIRED",
            "latency_ms": round(elapsed, 2),
            "holder": response["Attributes"]["holder"]["S"],
        }

    except ClientError as exc:
        elapsed = (time.perf_counter() - started) * 1000

        code = exc.response["Error"]["Code"]

        result = "REJECTED" if code == "ConditionalCheckFailedException" else "ERROR"

        return {
            "worker": owner,
            "result": result,
            "latency_ms": round(elapsed, 2),
            "error": code,
        }

    except BotoCoreError as exc:
        elapsed = (time.perf_counter() - started) * 1000

        return {
            "worker": owner,
            "result": "ERROR",
            "latency_ms": round(elapsed, 2),
            "error": type(exc).__name__,
        }


# ==========================================================
# Execute one round
# ==========================================================


def run_round(round_number):
    upload_id = f"c1-{RUN_ID}-round-{round_number}"

    source_version = f"synthetic-version-{RUN_ID}"

    barrier = threading.Barrier(CONCURRENCY)

    print()
    print("=" * 75)
    print(f"ROUND {round_number}")
    print(f"UPLOAD ID: {upload_id}")
    print("=" * 75)

    with ThreadPoolExecutor(max_workers=CONCURRENCY) as executor:
        futures = [
            executor.submit(
                claim_upload,
                worker_number,
                upload_id,
                source_version,
                barrier,
            )
            for worker_number in range(
                1,
                CONCURRENCY + 1,
            )
        ]

        results = [future.result() for future in futures]

    for result in results:
        print(
            f"{result['worker']:<25}"
            f"{result['result']:<15}"
            f"{result['latency_ms']:>10.2f} ms",
            result.get("error", ""),
        )

    winners = [result for result in results if result["result"] == "ACQUIRED"]

    rejected = [result for result in results if result["result"] == "REJECTED"]

    errors = [result for result in results if result["result"] == "ERROR"]

    # Strongly consistent read of the final ownership record.

    response = client.get_item(
        TableName=TABLE_NAME,
        Key={
            "upload_id": {
                "S": upload_id,
            }
        },
        ConsistentRead=True,
    )

    item = response.get("Item", {})

    stored_holder = item.get("holder", {}).get("S")

    stored_phase = item.get("phase", {}).get("S")

    stored_version = item.get("source_version", {}).get("S")

    passed = (
        len(winners) == 1
        and len(rejected) == CONCURRENCY - 1
        and len(errors) == 0
        and stored_holder == winners[0]["worker"]
        and stored_phase == "WORKING"
        and stored_version == source_version
    )

    print()
    print(f"Successful claims : {len(winners)}")
    print(f"Rejected claims   : {len(rejected)}")
    print(f"Unexpected errors : {len(errors)}")
    print(f"Stored owner      : {stored_holder}")
    print(f"Stored phase      : {stored_phase}")
    print(f"Round result      : {'PASS' if passed else 'FAIL'}")

    return {
        "upload_id": upload_id,
        "successful": len(winners),
        "rejected": len(rejected),
        "errors": len(errors),
        "passed": passed,
        "latencies": [result["latency_ms"] for result in results],
    }


# ==========================================================
# Main test
# ==========================================================


def main():
    print("=" * 75)
    print("FRAMEFEED V1 - C1 CONCURRENT UPLOAD CLAIM TEST")
    print("=" * 75)

    print(f"RUN_ID={RUN_ID}")
    print(f"Table: {TABLE_NAME}")
    print(f"Concurrent claimants: {CONCURRENCY}")
    print(f"Rounds: {ROUNDS}")

    print(
        "Started UTC:",
        datetime.now(UTC).isoformat(),
    )

    summaries = []

    for round_number in range(1, ROUNDS + 1):
        summary = run_round(round_number)

        summaries.append(summary)

        if round_number < ROUNDS:
            time.sleep(2)

    latencies = [latency for summary in summaries for latency in summary["latencies"]]

    latencies.sort()

    success_count = sum(result["successful"] for result in summaries)

    rejected_count = sum(result["rejected"] for result in summaries)

    error_count = sum(result["errors"] for result in summaries)

    passed_rounds = sum(result["passed"] for result in summaries)

    p95_index = max(
        0,
        (95 * len(latencies) + 99) // 100 - 1,
    )

    all_passed = (
        passed_rounds == ROUNDS
        and success_count == ROUNDS
        and rejected_count == ROUNDS * (CONCURRENCY - 1)
        and error_count == 0
    )

    report = {
        "run_id": RUN_ID,
        "rounds": ROUNDS,
        "concurrency": CONCURRENCY,
        "total_attempts": len(latencies),
        "successful_claims": success_count,
        "rejected_claims": rejected_count,
        "unexpected_errors": error_count,
        "passed_rounds": passed_rounds,
        "average_latency_ms": round(
            statistics.mean(latencies),
            2,
        ),
        "p95_latency_ms": latencies[p95_index],
        "maximum_latency_ms": max(latencies),
        "result": "PASS" if all_passed else "FAIL",
    }

    print()
    print("=" * 75)
    print("FINAL REPORT")
    print("=" * 75)

    print(json.dumps(report, indent=2))

    print(
        "Finished UTC:",
        datetime.now(UTC).isoformat(),
    )

    if not all_passed:
        raise SystemExit(1)


if __name__ == "__main__":
    main()
