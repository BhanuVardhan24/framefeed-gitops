import json
import os
from http.cookiejar import CookieJar
from urllib.error import HTTPError
from urllib.parse import urlencode
from urllib.request import (
    HTTPCookieProcessor,
    Request,
    build_opener,
)

base = os.environ.get(
    "TEST_URL",
    "http://127.0.0.1:8085",
).rstrip("/")

cookies = CookieJar()
client = build_opener(HTTPCookieProcessor(cookies))


def request(path, data=None):
    body = (
        json.dumps(data).encode()
        if data is not None
        else None
    )

    req = Request(
        base + path,
        data=body,
        headers={
            "Content-Type": "application/json",
            "X-Framefeed": "1",
        },
    )

    with client.open(req, timeout=10) as response:
        return json.load(response)


def expect_error(path, status):
    try:
        request(path)
    except HTTPError as exc:
        if exc.code != status:
            raise RuntimeError(
                f"Expected {status}, got {exc.code}"
            ) from exc

        print(f"PASS {path}: HTTP {status}")
        return

    raise RuntimeError(
        f"Expected HTTP {status} for {path}"
    )


expect_error("/v2/feed/all", 401)

request(
    "/auth/login",
    {
        "name": "key",
        "pw": "key12345",
    },
)
print("PASS authentication")

release = request("/release")

if release["version"] != "v2":
    raise RuntimeError("Wrong application version")

original = request("/feed/all")

expected_ids = [
    item["id"]
    for item in original["items"]
]

if len(expected_ids) != 9:
    raise RuntimeError(
        f"Expected 9 staging items, got {len(expected_ids)}"
    )

collected = []
cursor = ""
page = 0
sizes = []

while True:
    page += 1

    if page > 10:
        raise RuntimeError("Pagination loop detected")

    params = urlencode({"cursor": cursor})

    response = request(
        "/v2/feed/all?" + params
    )

    rows = response["items"]

    if len(rows) > 3:
        raise RuntimeError("Page exceeded size 3")

    sizes.append(len(rows))

    identifiers = [
        row["id"]
        for row in rows
    ]

    collected.extend(identifiers)

    print(
        f"Page {page}: "
        f"items={len(rows)}, "
        f"has_more={response['has_more']}, "
        f"cache={response['cache']}"
    )

    cursor = response["next_cursor"]

    if not cursor:
        break

if sizes != [3, 3, 3]:
    raise RuntimeError("Unexpected page sizes")

if len(collected) != len(set(collected)):
    raise RuntimeError("Duplicate records detected")

if collected != expected_ids:
    raise RuntimeError(
        "V1 and V2 item order or content differs"
    )

expect_error(
    "/v2/feed/all?cursor=invalid",
    400,
)

print("PASS existing V1 endpoint")
print("PASS all 9 items preserved")
print("PASS deterministic ordering")
print("PASS no duplicate records")
print("PASS V2 pagination")