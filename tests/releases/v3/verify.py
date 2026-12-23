import json
from http.cookiejar import CookieJar
from urllib.error import HTTPError
from urllib.request import (
    HTTPCookieProcessor,
    Request,
    build_opener,
)

BASE = "http://127.0.0.1:8085"

client = build_opener(
    HTTPCookieProcessor(CookieJar())
)


def request(path, data=None):
    body = (
        json.dumps(data).encode()
        if data is not None
        else None
    )

    req = Request(
        BASE + path,
        data=body,
        headers={
            "Content-Type": "application/json",
            "X-Framefeed": "1",
        },
    )

    with client.open(req, timeout=10) as response:
        return json.load(response)


def require(condition, message):
    if not condition:
        raise RuntimeError(message)

    print("PASS", message)


try:
    request("/v3/uploads/status")
except HTTPError as exc:
    require(
        exc.code == 401,
        "Unauthenticated access rejected",
    )
else:
    raise RuntimeError("Authentication missing")


release = request("/release")

require(
    release["version"] == "v3",
    "V3 release active",
)

request(
    "/auth/login",
    {
        "name": "key",
        "pw": "key12345",
    },
)

print("PASS staging login")

status = request("/v3/uploads/status")

require(
    status["processing"] == 2,
    "Two processing uploads",
)

require(
    status["failed"] == 1,
    "One failed upload",
)

require(
    any(
        item["delayed"]
        for item in status["uploads"]
    ),
    "Delayed media detected",
)

require(
    all(
        item["can_retry"]
        == (item["state"] == "failed")
        for item in status["uploads"]
    ),
    "Only failed uploads eligible for retry",
)

page = request("/v2/feed/all")

require(
    page["version"] == "v2",
    "Existing V2 API contract preserved",
)

require(
    len(page["items"]) == 3,
    "Pagination preserved",
)

require(
    bool(page["next_cursor"]),
    "Next cursor available",
)

original = request("/feed/all")

require(
    len(original["items"]) == 9,
    "Nine published staging posts preserved",
)

require(
    all(
        item["id"]
        not in {
            upload["id"]
            for upload in status["uploads"]
        }
        for item in original["items"]
    ),
    "Unfinished uploads excluded from timeline",
)

print("V3 staging validation completed")