#!/usr/bin/env python3
"""Find or register an iOS app in the shared Firebase project and download its config.

The service account JSON comes from the FIREBASE_SERVICE_ACCOUNT environment
variable (a GitHub secret). The script signs a short-lived Google OAuth token
with openssl, so it needs no extra Python packages. It never prints secrets.

    firebase_config.py --bundle-id com.example.app [--display-name NAME] [--out FILE]

FIREBASE_PROJECT_ID may be set to pick a project; by default the service
account's own project is used.
"""
import argparse
import base64
import json
import os
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.parse
import urllib.request

FIREBASE = "https://firebase.googleapis.com/v1beta1"
SCOPE = "https://www.googleapis.com/auth/firebase https://www.googleapis.com/auth/cloud-platform"


def die(message):
    print(f"::error::{message}")
    sys.exit(1)


def b64url(raw):
    return base64.urlsafe_b64encode(raw).rstrip(b"=").decode()


def load_account():
    raw = os.environ.get("FIREBASE_SERVICE_ACCOUNT", "").strip()
    if not raw:
        die("Secret FIREBASE_SERVICE_ACCOUNT is empty")
    if not raw.startswith("{"):
        try:
            raw = base64.b64decode(raw).decode()
        except Exception:
            die("FIREBASE_SERVICE_ACCOUNT is neither JSON nor base64 JSON")
    try:
        account = json.loads(raw)
    except json.JSONDecodeError:
        die("FIREBASE_SERVICE_ACCOUNT is not valid JSON: paste the whole downloaded .json file")
    for field in ("client_email", "private_key"):
        if field not in account:
            die(f"The service account JSON has no '{field}'")
    return account


def get_token(account):
    now = int(time.time())
    token_uri = account.get("token_uri", "https://oauth2.googleapis.com/token")
    header = b64url(json.dumps({"alg": "RS256", "typ": "JWT"}).encode())
    claims = b64url(json.dumps({"iss": account["client_email"], "scope": SCOPE,
                                "aud": token_uri, "iat": now, "exp": now + 3600}).encode())
    signing_input = f"{header}.{claims}".encode()
    with tempfile.NamedTemporaryFile("w", delete=False) as key_file:
        key_file.write(account["private_key"])
        key_path = key_file.name
    try:
        os.chmod(key_path, 0o600)
        signature = subprocess.run(["openssl", "dgst", "-sha256", "-sign", key_path],
                                   input=signing_input, capture_output=True, check=True).stdout
    finally:
        os.remove(key_path)
    form = urllib.parse.urlencode({
        "grant_type": "urn:ietf:params:oauth:grant-type:jwt-bearer",
        "assertion": f"{header}.{claims}.{b64url(signature)}",
    }).encode()
    try:
        with urllib.request.urlopen(urllib.request.Request(token_uri, data=form), timeout=30) as resp:
            return json.load(resp)["access_token"]
    except urllib.error.HTTPError as err:
        die(f"Google rejected the service account: HTTP {err.code} {err.read().decode(errors='replace')[:300]}")


def api(token, method, url, body=None):
    data = json.dumps(body).encode() if body is not None else None
    request = urllib.request.Request(url, data=data, method=method, headers={
        "Authorization": f"Bearer {token}", "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(request, timeout=60) as resp:
            return json.load(resp)
    except urllib.error.HTTPError as err:
        die(f"Firebase {method} {url.split('?')[0]} failed: HTTP {err.code} "
            f"{err.read().decode(errors='replace')[:500]}")


def check_analytics(token, project, app_id):
    """Warn when Google Analytics is not linked, because then events go nowhere."""
    request = urllib.request.Request(f"{FIREBASE}/projects/{project}/analyticsDetails",
                                     headers={"Authorization": f"Bearer {token}"})
    try:
        with urllib.request.urlopen(request, timeout=60) as resp:
            details = json.load(resp)
    except urllib.error.HTTPError as err:
        if err.code == 404:
            print("::warning::Google Analytics is not linked to this Firebase project, so no events "
                  "will show up. Firebase console -> Project settings -> Integrations -> Google Analytics -> Enable.")
        else:
            print(f"::warning::Could not check Google Analytics: HTTP {err.code}")
        return
    prop = details.get("analyticsProperty", {})
    print(f"Firebase: Google Analytics property {prop.get('displayName', '?')} ({prop.get('id', '?')})")
    streams = [m for m in details.get("streamMappings", []) if m.get("app", "").endswith(app_id)]
    if not streams:
        print("::warning::This app has no Google Analytics data stream yet. Open the app in the "
              "Firebase console once (Project settings -> Integrations -> Google Analytics) to create it.")


def existing_app(token, project, bundle_id):
    page_token = ""
    total = 0
    while True:
        url = f"{FIREBASE}/projects/{project}/iosApps?pageSize=100"
        if page_token:
            url += "&pageToken=" + urllib.parse.quote(page_token)
        page = api(token, "GET", url)
        apps = page.get("apps", [])
        total += len(apps)
        for app in apps:
            if app.get("bundleId") == bundle_id:
                return app["appId"], None
        page_token = page.get("nextPageToken", "")
        if not page_token:
            return None, total


def register(token, project, bundle_id, name):
    operation = api(token, "POST", f"{FIREBASE}/projects/{project}/iosApps",
                    {"bundleId": bundle_id, "displayName": name})
    for _ in range(60):
        if operation.get("done"):
            if "error" in operation:
                die(f"Firebase could not register the app: {operation['error']}")
            return operation["response"]["appId"]
        time.sleep(3)
        operation = api(token, "GET", f"{FIREBASE}/{operation['name']}")
    die("Firebase took too long to register the app")


def try_api(token, url):
    try:
        with urllib.request.urlopen(urllib.request.Request(
                url, headers={"Authorization": f"Bearer {token}"}), timeout=60) as resp:
            return json.load(resp), None
    except urllib.error.HTTPError as err:
        return None, err.code


def diagnose(token, account, bundle_id):
    """Print every Firebase project the service account sees, its iOS apps and Analytics link."""
    lines = [f"Service account project: {account.get('project_id', '?')}",
             f"FIREBASE_PROJECT_ID variable: {os.environ.get('FIREBASE_PROJECT_ID') or '(not set)'}", ""]
    projects, code = try_api(token, f"{FIREBASE}/projects?pageSize=100")
    if projects is None:
        lines.append(f"Cannot list projects: HTTP {code}")
        projects = {"results": [{"projectId": account.get("project_id")}]}
    for proj in projects.get("results", []):
        pid = proj.get("projectId")
        lines.append(f"Project {pid} ({proj.get('displayName', '')})")
        apps, code = try_api(token, f"{FIREBASE}/projects/{pid}/iosApps?pageSize=100")
        app_ids = {}
        for app in (apps or {}).get("apps", []):
            app_ids[app["appId"]] = app.get("bundleId")
            mark = "  <-- this app" if app.get("bundleId") == bundle_id else ""
            lines.append(f"  iOS app {app.get('bundleId')}{mark}")
        if apps is None:
            lines.append(f"  cannot list iOS apps: HTTP {code}")
        details, code = try_api(token, f"{FIREBASE}/projects/{pid}/analyticsDetails")
        if details is None:
            lines.append(f"  Google Analytics: {'NOT linked' if code == 404 else f'cannot read (HTTP {code})'}")
        else:
            prop = details.get("analyticsProperty", {})
            lines.append(f"  Google Analytics property {prop.get('displayName')} ({prop.get('id')})")
            for m in details.get("streamMappings", []):
                lines.append(f"    stream {m.get('streamId')} for {app_ids.get(m.get('app', '').split('/')[-1], m.get('app'))}")
        lines.append("")
    text = "\n".join(lines)
    print(text)
    summary = os.environ.get("GITHUB_STEP_SUMMARY")
    if summary:
        with open(summary, "a") as f:
            f.write("### Firebase diagnostics\n```\n" + text + "\n```\n")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--bundle-id", required=True)
    parser.add_argument("--display-name", default="")
    parser.add_argument("--out", default="")
    parser.add_argument("--diagnose", action="store_true",
                        help="only print projects, apps and Analytics links the account sees")
    args = parser.parse_args()

    account = load_account()
    project = os.environ.get("FIREBASE_PROJECT_ID") or account.get("project_id")
    if not project:
        die("Cannot tell which Firebase project to use")
    token = get_token(account)
    if args.diagnose:
        diagnose(token, account, args.bundle_id)
        return

    app_id, count = existing_app(token, project, args.bundle_id)
    if app_id:
        print(f"Firebase: app {args.bundle_id} is already registered")
    else:
        print(f"Firebase: the project has {count} iOS apps")
        if count >= 25:
            print(f"::warning::The shared Firebase project already has {count} iOS apps; the limit is 30.")
        app_id = register(token, project, args.bundle_id, args.display_name or args.bundle_id)
        print(f"Firebase: registered {args.bundle_id}")

    check_analytics(token, project, app_id)

    if args.out:
        config = api(token, "GET", f"{FIREBASE}/projects/{project}/iosApps/{app_id}/config")
        with open(args.out, "wb") as f:
            f.write(base64.b64decode(config["configFileContents"]))
        print("Firebase: GoogleService-Info.plist downloaded")


if __name__ == "__main__":
    main()
