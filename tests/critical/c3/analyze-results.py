import json
import math
from datetime import datetime
from pathlib import Path

requests = [
    json.loads(line)
    for line in Path("/tmp/framefeed-c3-requests.jsonl").read_text().splitlines()
]


recovery = Path("/tmp/framefeed-c3-recovery.log").read_text().splitlines()


def read_value(name):
    return next(
        line.split("=", 1)[1] for line in recovery if line.startswith(name + "=")
    )


fault_time = int(read_value("FAULT_EPOCH"))

recovery_seconds = int(read_value("SERVICE_READY_SECONDS"))

recovery_time = fault_time + recovery_seconds


def percentile(values, p):
    if not values:
        return None

    ordered = sorted(values)

    index = max(
        0,
        math.ceil(len(ordered) * p / 100) - 1,
    )

    return round(ordered[index], 2)


def timestamp(record):
    return datetime.fromisoformat(record["timestamp"]).timestamp()


for service in ("all", "photos", "reels", "posts"):
    records = [item for item in requests if item["service"] == service]

    groups = {
        "BEFORE": [],
        "DURING": [],
        "AFTER": [],
    }

    for record in records:
        current = timestamp(record)

        if current < fault_time:
            groups["BEFORE"].append(record)

        elif current < recovery_time:
            groups["DURING"].append(record)

        else:
            groups["AFTER"].append(record)

    print()
    print("=" * 70)
    print("SERVICE:", service.upper())
    print("=" * 70)

    for phase, items in groups.items():
        successful = [item["latency_ms"] for item in items if item["success"]]

        failed = len(items) - len(successful)

        availability = (
            round(
                len(successful) / len(items) * 100,
                2,
            )
            if items
            else None
        )

        print(
            f"{phase:<10} "
            f"Requests={len(items):<5} "
            f"Failures={failed:<4} "
            f"Success={availability}% "
            f"P95={percentile(successful, 95)}ms"
        )

    if service == "photos":
        failures = [
            item
            for item in records
            if not item["success"] and timestamp(item) >= fault_time
        ]

        if failures:
            first_failure = min(timestamp(item) for item in failures)

            last_failure = max(timestamp(item) for item in failures)

            successful_after = [
                timestamp(item)
                for item in records
                if item["success"] and timestamp(item) > last_failure
            ]

            if successful_after:
                observed_window = min(successful_after) - first_failure

                print(
                    "Observed Photos failure window:",
                    round(observed_window, 2),
                    "seconds",
                )

            else:
                print("No successful request observed after the final Photos failure.")

        else:
            print("No Photos interruption captured.")


print()
print(
    "Kubernetes Service recovery:",
    recovery_seconds,
    "seconds",
)
