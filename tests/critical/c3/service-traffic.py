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
from datetime import UTC, datetime
from http.cookiejar import CookieJar
from urllib.parse import urlparse

BASE_URL = os.environ["BASE_URL"].rstrip("/")

DURATION = 180

INTERVAL = 2

REQUEST_TIMEOUT = 15

ENDPOINTS = {
    "all": "/feed/all",
    "photos": "/feed/photos",
    "reels": "/feed/reels",
    "posts": "/feed/posts",
}

RESULT_FILE = "/tmp/framefeed-c3-requests.jsonl"

SUMMARY_FILE = "/tmp/framefeed-c3-summary.json"


parsed = urlparse(BASE_URL)

if (
    parsed.scheme != "http"
    or not parsed.hostname
    or not parsed.hostname.endswith(".elb.amazonaws.com")
):
    raise RuntimeError("Unexpected FrameFeed ALB URL")


def utc_now():
    return datetime.now(UTC).isoformat()


def percentile(values, percent):
    if not values:
        return None

    values = sorted(values)

    index = max(
        0,
        math.ceil(len(values) * percent / 100) - 1,
    )

    return round(values[index], 2)


# ==========================================================
# Authenticate once
# ==========================================================

username = input("FrameFeed username: ").strip().lower()

password = getpass.getpass("FrameFeed password: ")

jar = CookieJar()

opener = urllib.request.build_opener(urllib.request.HTTPCookieProcessor(jar))

payload = json.dumps(
    {
        "name": username,
        "pw": password,
    }
).encode()

login_request = urllib.request.Request(
    BASE_URL + "/auth/login",
    data=payload,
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
    raise SystemExit(f"Authentication failed: HTTP {exc.code}") from exc


if login_result.get("user") != username:
    raise RuntimeError("Unexpected login response")


cookie_header = "; ".join(f"{cookie.name}={cookie.value}" for cookie in jar)

if not cookie_header:
    raise RuntimeError("Missing session cookie")


del password
del payload
del login_request


# ==========================================================
# Request execution
# ==========================================================


def send_request(service, path):
    request_time = utc_now()

    started = time.perf_counter()

    status = 0
    success = False
    error = None

    try:
        request = urllib.request.Request(
            BASE_URL + path,
            headers={
                "Cookie": cookie_header,
                "Accept": "application/json",
                "User-Agent": "FrameFeed-C3-Lab",
                "Connection": "close",
            },
            method="GET",
        )

        with urllib.request.urlopen(
            request,
            timeout=REQUEST_TIMEOUT,
        ) as response:
            status = response.status

            data = json.loads(response.read())

            success = (
                status == 200
                and data.get("user") == username
                and isinstance(data.get("items"), list)
            )

            if success and service != "all":
                success = all(item.get("kind") == service for item in data["items"])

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
        TypeError,
    ) as exc:
        error = type(exc).__name__

    latency = (time.perf_counter() - started) * 1000

    return {
        "timestamp": request_time,
        "service": service,
        "endpoint": path,
        "status": status,
        "success": success,
        "latency_ms": round(latency, 2),
        "error": error,
    }


# ==========================================================
# Pre-test validation
# ==========================================================

print()
print("Authentication successful")
print("Validating all endpoints...")

for service, path in ENDPOINTS.items():
    check = send_request(service, path)

    print(
        service,
        check["status"],
        check["latency_ms"],
        "ms",
    )

    if not check["success"]:
        raise SystemExit(f"Baseline failed for {service}")


# ==========================================================
# Continuous independent endpoint traffic
# ==========================================================

results = []

lock = threading.Lock()

start = time.monotonic()

start_utc = utc_now()


def service_loop(service, path):
    next_request = start

    while time.monotonic() - start < DURATION:
        current = time.monotonic()

        if current < next_request:
            time.sleep(
                min(
                    next_request - current,
                    0.1,
                )
            )
            continue

        record = send_request(service, path)

        with lock:
            results.append(record)

            if not record["success"]:
                print(
                    "FAILURE",
                    json.dumps(record),
                    flush=True,
                )

        next_request += INTERVAL

        if next_request < time.monotonic():
            next_request = time.monotonic() + INTERVAL


print()
print("=" * 70)
print("FRAMEFEED C3 - SERVICE FAULT ISOLATION")
print("=" * 70)

print("Started UTC:", start_utc)
print("Duration:", DURATION)
print("Request interval per endpoint:", INTERVAL)
print("Total target RPS:", len(ENDPOINTS) / INTERVAL)
print("=" * 70, flush=True)


threads = []

for service, path in ENDPOINTS.items():
    thread = threading.Thread(
        target=service_loop,
        args=(service, path),
        name=service,
    )

    threads.append(thread)

    thread.start()


while any(thread.is_alive() for thread in threads):
    time.sleep(5)

    elapsed = time.monotonic() - start

    with lock:
        print(
            f"\nElapsed: {elapsed:.0f}s",
            flush=True,
        )

        for service in ENDPOINTS:
            records = [item for item in results if item["service"] == service]

            passed = sum(item["success"] for item in records)

            failed = len(records) - passed

            print(
                f"{service:<10} "
                f"Total={len(records):<4} "
                f"Success={passed:<4} "
                f"Failed={failed:<4}",
                flush=True,
            )


for thread in threads:
    thread.join()


# ==========================================================
# Save request-level evidence
# ==========================================================

results.sort(key=lambda item: item["timestamp"])

with open(
    RESULT_FILE,
    "w",
    encoding="utf-8",
) as file:
    file.writelines(json.dumps(item) + "\n" for item in results)


# ==========================================================
# Final report
# ==========================================================

summary = {
    "test": "C3",
    "started_utc": start_utc,
    "finished_utc": utc_now(),
    "duration_seconds": DURATION,
    "services": {},
}


for service in ENDPOINTS:
    records = [item for item in results if item["service"] == service]

    successful = [item for item in records if item["success"]]

    failures = [item for item in records if not item["success"]]

    latency = [item["latency_ms"] for item in successful]

    status_codes = Counter(str(item["status"]) for item in records)

    total = len(records)

    summary["services"][service] = {
        "total_requests": total,
        "successful": len(successful),
        "failed": len(failures),
        "success_rate_percent": round(
            100 * len(successful) / total,
            3,
        )
        if total
        else 0,
        "http_status_codes": dict(status_codes),
        "average_latency_ms": round(
            statistics.mean(latency),
            2,
        )
        if latency
        else None,
        "p50_latency_ms": percentile(latency, 50),
        "p95_latency_ms": percentile(latency, 95),
        "p99_latency_ms": percentile(latency, 99),
        "maximum_latency_ms": (max(latency) if latency else None),
    }


unrelated_services = [
    "all",
    "reels",
    "posts",
]

unrelated_healthy = all(
    summary["services"][service]["failed"] == 0
    and summary["services"][service]["total_requests"] > 0
    for service in unrelated_services
)

photos_failures = summary["services"]["photos"]["failed"]

if not unrelated_healthy:
    summary["isolation_result"] = "REVIEW"

elif photos_failures == 0:
    summary["isolation_result"] = "NO_INTERRUPTION_OBSERVED"

else:
    summary["isolation_result"] = "ISOLATION_OBSERVED"


with open(
    SUMMARY_FILE,
    "w",
    encoding="utf-8",
) as file:
    json.dump(
        summary,
        file,
        indent=2,
    )


print()
print("=" * 70)
print("FINAL C3 TRAFFIC REPORT")
print("=" * 70)

print(json.dumps(summary, indent=2))

print("Request evidence:", RESULT_FILE)
print("Summary:", SUMMARY_FILE)
