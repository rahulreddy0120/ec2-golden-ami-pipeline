import boto3
import requests
import os
import time

# === Configuration ===
SSM_CLIENT_ID = "/crowdstrike/golden_ami/client_id"
SSM_CLIENT_SECRET = "/crowdstrike/golden_ami/client_secret"
CROWDSTRIKE_BASE = "https://api.laggar.gcw.crowdstrike.com"
AWS_REGION = os.getenv("AWS_REGION", "us-east-1")
S3_BUCKET = "falcon-sensors-downloader"

# === AWS Clients ===
session = boto3.Session(region_name=AWS_REGION)
ssm = session.client("ssm")
s3 = session.client("s3")


# ------------------------------
# Helpers
# ------------------------------
def get_ssm_param(name):
    """Fetch secure SSM parameter"""
    return ssm.get_parameter(Name=name, WithDecryption=True)["Parameter"]["Value"]


def get_token():
    """Authenticate to CrowdStrike API"""
    client_id = get_ssm_param(SSM_CLIENT_ID)
    client_secret = get_ssm_param(SSM_CLIENT_SECRET)

    resp = requests.post(
        f"{CROWDSTRIKE_BASE}/oauth2/token",
        data={"client_id": client_id, "client_secret": client_secret},
        timeout=20,
    )
    resp.raise_for_status()
    token = resp.json().get("access_token")
    if not token:
        raise ValueError("Failed to obtain CrowdStrike token")
    return token


def list_installers(token, limit=500):
    """List all available installers"""
    headers = {"Authorization": f"Bearer {token}"}
    url = f"{CROWDSTRIKE_BASE}/sensors/combined/installers/v2"
    resp = requests.get(url, headers=headers, params={"limit": limit}, timeout=30)
    resp.raise_for_status()
    return resp.json().get("resources", [])


def download_installer(token, sha256, filename):
    """Download installer file locally"""
    headers = {"Authorization": f"Bearer {token}"}
    url = f"{CROWDSTRIKE_BASE}/sensors/entities/download-installer/v2?id={sha256}"

    print(f"[*] Downloading installer: {filename}")
    resp = requests.get(url, headers=headers, stream=True, timeout=120)
    if resp.status_code == 403:
        raise PermissionError("403 Forbidden: Check GovCloud Falcon API permissions.")
    resp.raise_for_status()

    local_path = f"/tmp/{filename}"
    with open(local_path, "wb") as f:
        for chunk in resp.iter_content(chunk_size=8192):
            if chunk:
                f.write(chunk)

    print(f"[✔] Saved: {local_path}")
    return local_path


def upload_to_s3(local_file, bucket, key):
    """Upload file to S3"""
    print(f"[*] Uploading {local_file} to s3://{bucket}/{key}")
    s3.upload_file(local_file, bucket, key)
    print(f"[✔] Uploaded {key}")


def update_latest_pointer(bucket, filename, os_name, arch, file_type):
    """Update 'latest-*' S3 pointer for easier consumption"""
    ext = {"exe": "exe", "deb": "deb", "rpm": "rpm"}.get(file_type, "bin")

    # Normalize OS name
    os_name = os_name.lower().replace(" ", "-")
    if "amzn" in os_name or "amazon" in os_name:
        os_label = "amazon-linux"
    elif "ubuntu" in os_name:
        os_label = "ubuntu"
    elif "windows" in os_name:
        os_label = "windows"
    else:
        os_label = os_name

    # Normalize architecture (default x86_64 if not set)
    arch_label = arch.lower() if arch else "x86_64"

    # Compose deterministic key
    latest_key = f"falcon-sensors/latest-{os_label}-{arch_label}.{ext}"

    print(f"[*] Updating latest pointer: {latest_key}")
    s3.copy_object(
        Bucket=bucket,
        CopySource={"Bucket": bucket, "Key": f"falcon-sensors/{filename}"},
        Key=latest_key,
    )
    print(f"[✔] Updated latest pointer to {latest_key}")


def find_latest(installers, os_name, os_version=None, arch=None, file_type=None):
    """Find the newest matching installer"""
    matches = []
    for inst in installers:
        if inst.get("os") != os_name:
            continue
        if os_version and os_version not in inst.get("os_version", ""):
            continue
        if file_type and inst.get("file_type") != file_type:
            continue
        if arch and arch not in inst.get("architectures", []):
            continue
        matches.append(inst)

    if not matches:
        return None

    # Sort newest first
    return sorted(matches, key=lambda x: x.get("release_date", ""), reverse=True)[0]


# ------------------------------
# Main runner
# ------------------------------
def run():
    token = get_token()
    print("[*] Authenticated with CrowdStrike API")

    installers = list_installers(token)
    print(f"[*] Found {len(installers)} installers")

    targets = [
        {"os": "Amazon Linux", "os_version": "2023", "arch": "x86_64", "file_type": "rpm"},
        {"os": "Amazon Linux", "os_version": "2023", "arch": "arm64", "file_type": "rpm"},
        {"os": "Ubuntu", "os_version": "20", "arch": "x86_64", "file_type": "deb"},
        {"os": "Ubuntu", "os_version": "20", "arch": "arm64", "file_type": "deb"},  # ✅ new
        {"os": "Windows", "os_version": None, "arch": "x86_64", "file_type": "exe"},
    ]

    for t in targets:
        latest = find_latest(
            installers,
            os_name=t["os"],
            os_version=t.get("os_version"),
            arch=t.get("arch"),
            file_type=t.get("file_type"),
        )
        if not latest:
            print(f"[!] No installer found for {t}")
            continue

        filename = latest.get("name", f"{t['os']}-{t['arch']}.{t['file_type']}")
        sha256 = latest.get("sha256")
        print(f"[*] Found: {filename}")
        local_path = None
        try:
            local_path = download_installer(token, sha256, filename)
            upload_to_s3(local_path, S3_BUCKET, f"falcon-sensors/{filename}")
            update_latest_pointer(S3_BUCKET, filename, t["os"], t["arch"], t["file_type"])
        finally:
            if os.path.exists(local_path):
                os.remove(local_path)


# ------------------------------
# Lambda entrypoint
# ------------------------------
def lambda_handler(event, context):
    start = time.time()
    try:
        run()
        return {"status": "success", "duration": round(time.time() - start, 2)}
    except Exception as e:
        print(f"[✖] ERROR: {e}")
        raise
