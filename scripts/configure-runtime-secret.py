import json
import secrets
import subprocess
from urllib.parse import quote


REGION = "ap-south-1"
ACCOUNT = "873655192088"
SECRET_ID = "framefeed/v1/runtime"


def execute(*args, input_data=None):
    result = subprocess.run(
        args,
        input=input_data,
        capture_output=True,
        text=True,
        check=False,
    )

    if result.returncode != 0:
        raise RuntimeError(result.stderr.strip())

    return result.stdout.strip()


def tf_output(name):
    return execute(
        "terraform",
        "-chdir=infra/data",
        "output",
        "-raw",
        name,
    )


def aws(*args, input_data=None):
    return execute(
        "aws",
        *args,
        "--region",
        REGION,
        "--output",
        "json",
        input_data=input_data,
    )


identity = json.loads(
    aws("sts", "get-caller-identity")
)

if identity["Account"] != ACCOUNT:
    raise RuntimeError("Unexpected AWS account")


metadata = json.loads(
    aws(
        "secretsmanager",
        "describe-secret",
        "--secret-id",
        SECRET_ID,
    )
)

existing = {}

versions = metadata.get(
    "VersionIdsToStages",
    {},
)

if any("AWSCURRENT" in stages for stages in versions.values()):
    current = json.loads(
        aws(
            "secretsmanager",
            "get-secret-value",
            "--secret-id",
            SECRET_ID,
        )
    )

    existing = json.loads(current["SecretString"])


db_host = tf_output("postgres_address")
db_port = tf_output("postgres_port")
db_name = tf_output("postgres_database")

redis_host = tf_output("redis_primary_endpoint")
redis_port = tf_output("redis_port")
redis_password = tf_output("redis_auth_token")

db_user = "framefeed_app"

db_password = existing.get(
    "APP_DB_PASSWORD",
    secrets.token_urlsafe(32),
)

session_key = existing.get(
    "SESSION_KEY",
    secrets.token_hex(48),
)

demo_password = existing.get(
    "DEMO_PASS",
    secrets.token_urlsafe(18),
)

database_url = (
    f"postgresql://{db_user}:"
    f"{quote(db_password, safe='')}"
    f"@{db_host}:{db_port}/{db_name}"
    "?sslmode=require"
)

redis_url = (
    f"rediss://:{quote(redis_password, safe='')}"
    f"@{redis_host}:{redis_port}/0"
)

payload = {
    **existing,
    "DATABASE_URL": database_url,
    "REDIS_URL": redis_url,
    "SESSION_KEY": session_key,
    "DEMO_PASS": demo_password,
    "APP_DB_PASSWORD": db_password,
}

if payload == existing:
    print("Runtime configuration already up to date.")
else:
    aws(
        "secretsmanager",
        "put-secret-value",
        "--secret-id",
        SECRET_ID,
        "--secret-string",
        "file:///dev/stdin",
        input_data=json.dumps(payload),
    )

    print("Runtime secret updated successfully.")

print("Configured keys:")

for key in sorted(payload):
    print(f"  {key}")