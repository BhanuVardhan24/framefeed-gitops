import getpass
import json
import math
import os
import statistics
import threading
import time
import urllib.error
import urllib.request
from collections import Counter
from concurrent.futures import ThreadPoolExecutor
from datetime import UTC, datetime
from http.cookiejar import CookieJar
from urllib.parse import urlparse

BASE_URL = os.environ["BASE_URL"].rstrip("/")

DURATION_SECONDS = 180
REQUESTS_PER_SECOND = 5
MAX_WORKERS = 10
REQUEST_TIMEOUT = 5

RESULT_FILE = "/tmp/framefeed-c2-requests.jsonl"
SUMMARY_FILE = "/tmp/framefeed-c2-summary.json"

parsed = urlparse(BASE_URL)

if (
    parsed.scheme != "http"
    or not parsed.hostname
    or not parsed.hostname.endswith(".elb.amazonaws.com")
):
    raise RuntimeError("Unexpected application URL")


def utc_now():
    return datetime.now(UTC).isoformat()


def percentile(values, percent):
    if not values:
        return None

    ordered = sorted(values)

    index = max(
        0,
        math.ceil(len(ordered) * percent / 100) - 1,
    )

    return round(ordered[index], 2)


# ==========================================================
# Authenticate once before starting the test
# ==========================================================

username = input("FrameFeed test username: ").strip().lower()

password = getpass.getpass("FrameFeed test password: ")

cookie_jar = CookieJar()

opener = urllib.request.build_opener(urllib.request.HTTPCookieProcessor(cookie_jar))

login_payload = json.dumps(
    {
        "name": username,
        "pw": password,
    }
).encode()

login_request = urllib.request.Request(
    BASE_URL + "/auth/login",
    data=login_payload,
    headers={
        "Content-Type": "application/json",
        "X-Framefeed": "1",
    },
    method="POST",
)

try:
    with opener.open(
        login_request,
        timeout=10,
    ) as response:
        login_result = json.loads(response.read())

except urllib.error.HTTPError as exc:
    raise SystemExit(f"Login failed with HTTP {exc.code}") from exc


if login_result.get("user") != username:
    raise RuntimeError("Unexpected authenticated user")


cookie_header = "; ".join(f"{cookie.name}={cookie.value}" for cookie in cookie_jar)

if not cookie_header:
    raise RuntimeError("Session cookie was not received")


del password
del login_payload
del login_request

print("Authentication successful", flush=True)


# ==========================================================
# Prepare execution
# ==========================================================

results = []

lock = threading.Lock()

slots = threading.BoundedSemaphore(MAX_WORKERS)

start = time.monotonic()

started_utc = utc_now()


def request_once(request_number):
    request_start = time.monotonic()

    timestamp = utc_now()

    status = 0
    success = False
    error = None

    try:
        request = urllib.request.Request(
            BASE_URL + "/feed/all",
            headers={
                "Cookie": cookie_header,
                "Accept": "application/json",
                "User-Agent": "FrameFeed-C2-Lab",
                "Connection": "close",
            },
            method="GET",
        )

        with urllib.request.urlopen(
            request,
            timeout=REQUEST_TIMEOUT,
        ) as response:
            status = response.status

            payload = json.loads(response.read())

            success = (
                status == 200
                and payload.get("user") == username
                and isinstance(payload.get("items"), list)
            )

            if not success:
                error = "INVALID_RESPONSE"

    except urllib.error.HTTPError as exc:
        status = exc.code
        error = f"HTTP_{exc.code}"

    except (
        urllib.error.URLError,
        TimeoutError,
        ConnectionError,
        OSError,
        ValueError,
        AttributeError,
    ) as exc:
        error = type(exc).__name__

    finally:
        elapsed_ms = (time.monotonic() - request_start) * 1000

        record = {
            "request": request_number,
            "timestamp": timestamp,
            "elapsed_seconds": round(
                request_start - start,
                3,
            ),
            "status": status,
            "success": success,
            "latency_ms": round(elapsed_ms, 2),
            "error": error,
        }

        with lock:
            results.append(record)

            if not success:
                print(
                    "REQUEST FAILURE",
                    json.dumps(record),
                    flush=True,
                )

        slots.release()


print("=" * 70)
print("FRAMEFEED C2 - GATEWAY POD REPLACEMENT")
print("=" * 70)
print("Started UTC:", started_utc)
print("Target RPS:", REQUESTS_PER_SECOND)
print("Duration:", DURATION_SECONDS)
print("Maximum concurrency:", MAX_WORKERS)
print("=" * 70, flush=True)


# ==========================================================
# Generate bounded traffic
# ==========================================================

next_request = start

request_number = 0
skipped = 0
last_report = 0

with ThreadPoolExecutor(max_workers=MAX_WORKERS) as executor:
    while True:
        now = time.monotonic()
        elapsed = now - start

        if elapsed >= DURATION_SECONDS:
            break

        if elapsed - last_report >= 5:
            with lock:
                completed = len(results)

                successful = sum(item["success"] for item in results)

                failures = completed - successful

            print(
                f"Elapsed={elapsed:.0f}s "
                f"Completed={completed} "
                f"Success={successful} "
                f"Failures={failures}",
                flush=True,
            )

            last_report = elapsed

        if now < next_request:
            time.sleep(min(next_request - now, 0.05))
            continue

        if slots.acquire(blocking=False):
            request_number += 1

            executor.submit(
                request_once,
                request_number,
            )

        else:
            skipped += 1

        next_request += 1 / REQUESTS_PER_SECOND

        if next_request < now - 1:
            next_request = now + 1 / REQUESTS_PER_SECOND


# ==========================================================
# Generate final report
# ==========================================================

results.sort(key=lambda item: item["request"])

with open(RESULT_FILE, "w", encoding="utf-8") as file:
    file.writelines(json.dumps(record) + "\n" for record in results)


successful_results = [item for item in results if item["success"]]

failed_results = [item for item in results if not item["success"]]

latencies = [item["latency_ms"] for item in successful_results]

status_counts = Counter(str(item["status"]) for item in results)

total = len(results)

success_count = len(successful_results)

failed_count = len(failed_results)

success_rate = success_count / total * 100 if total else 0

summary = {
    "test": "C2",
    "started_utc": started_utc,
    "finished_utc": utc_now(),
    "duration_seconds": DURATION_SECONDS,
    "target_rps": REQUESTS_PER_SECOND,
    "total_requests": total,
    "successful_requests": success_count,
    "failed_requests": failed_count,
    "skipped_requests": skipped,
    "success_rate_percent": round(success_rate, 4),
    "achieved_rps": round(
        total / DURATION_SECONDS,
        2,
    ),
    "status_codes": dict(status_counts),
    "average_latency_ms": (round(statistics.mean(latencies), 2) if latencies else None),
    "p50_latency_ms": percentile(latencies, 50),
    "p95_latency_ms": percentile(latencies, 95),
    "p99_latency_ms": percentile(latencies, 99),
    "maximum_latency_ms": (round(max(latencies), 2) if latencies else None),
    "result": (
        "PASS" if total > 0 and failed_count == 0 and skipped == 0 else "REVIEW"
    ),
}

with open(SUMMARY_FILE, "w", encoding="utf-8") as file:
    json.dump(summary, file, indent=2)


print()
print("=" * 70)
print("FINAL C2 TRAFFIC REPORT")
print("=" * 70)

print(json.dumps(summary, indent=2))

print()
print("Request evidence:", RESULT_FILE)
print("Summary:", SUMMARY_FILE)
