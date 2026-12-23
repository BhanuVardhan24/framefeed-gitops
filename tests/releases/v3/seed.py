import os
from urllib.parse import urlparse

from app.core import db

target = urlparse(os.environ["DATABASE_URL"])

if target.hostname != "v2-postgres":
    raise RuntimeError(
        "This fixture must run against staging"
    )

records = [
    (
        "30000000-0000-4000-8000-000000000001",
        "photos",
        "queued",
        0,
        5,
    ),
    (
        "30000000-0000-4000-8000-000000000002",
        "reels",
        "queued",
        1,
        90,
    ),
    (
        "30000000-0000-4000-8000-000000000003",
        "photos",
        "failed",
        3,
        180,
    ),
]

with db() as conn:
    for ident, kind, state, attempts, age in records:
        conn.execute(
            """
            INSERT INTO items(
                id,
                author,
                kind,
                body,
                state,
                attempts,
                created
            )
            VALUES(
                %s,
                'key',
                %s,
                'V3 staging fixture',
                %s,
                %s,
                now() - (%s * interval '1 second')
            )
            ON CONFLICT(id)
            DO UPDATE SET
                state = EXCLUDED.state,
                attempts = EXCLUDED.attempts,
                created = EXCLUDED.created
            """,
            (
                ident,
                kind,
                state,
                attempts,
                age,
            ),
        )

print("Created V3 staging fixtures")
print("1 queued photo")
print("1 delayed reel")
print("1 failed photo")