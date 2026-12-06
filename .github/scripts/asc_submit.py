#!/usr/bin/env python3
"""Create (or reuse) an App Store version, attach a build, fill "What's New"
in every language and send the version to App Review.

Environment: ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_P8, BUNDLE_ID, VERSION,
optional BUILD (build number; default: the newest valid build of VERSION),
optional DRY_RUN=1 (do everything except the final submit).
"""
import os
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from asc_store_texts import EDITABLE, api, every

WHATS_NEW = {
    "en": "Bug fixes and stability improvements.",
    "ru": "Исправления ошибок и улучшение стабильности.",
    "uk": "Виправлення помилок і покращення стабільності.",
    "de": "Fehlerbehebungen und Stabilitätsverbesserungen.",
    "fr": "Corrections de bugs et amélioration de la stabilité.",
    "es": "Corrección de errores y mejoras de estabilidad.",
    "it": "Correzioni di bug e miglioramenti della stabilità.",
    "pt": "Correções de erros e melhorias de estabilidade.",
    "pl": "Poprawki błędów i większa stabilność.",
    "tr": "Hata düzeltmeleri ve kararlılık iyileştirmeleri.",
    "nl": "Bugfixes en verbeterde stabiliteit.",
    "ja": "不具合の修正と安定性の向上。",
    "ko": "버그 수정 및 안정성 개선.",
    "zh-Hans": "修复错误并提升稳定性。",
    "zh-Hant": "修正錯誤並提升穩定性。",
}


def whats_new(locale):
    if locale in WHATS_NEW:
        return WHATS_NEW[locale]
    return WHATS_NEW.get(locale.split("-")[0], WHATS_NEW["en"])


def log(text):
    print(text)
    summary = os.environ.get("GITHUB_STEP_SUMMARY")
    if summary:
        with open(summary, "a", encoding="utf-8") as f:
            f.write(text + "\n")


def find_build(app_id, version, number):
    for _ in range(40):
        path = (f"/builds?filter[app]={app_id}&filter[preReleaseVersion.version]={version}"
                f"&sort=-uploadedDate&limit=20")
        if number:
            path += f"&filter[version]={number}"
        builds = api("GET", path).get("data", [])
        if builds:
            build = builds[0]
            state = build["attributes"]["processingState"]
            if state == "VALID":
                return build
            if state in ("FAILED", "INVALID"):
                sys.exit(f"::error::Build {build['attributes']['version']} is {state}")
            print(f"Build {build['attributes']['version']} is {state}, waiting…")
        else:
            print(f"No build {number or ''} for {version} yet, waiting…")
        time.sleep(30)
    sys.exit("::error::The build did not become ready in 20 minutes")


def main():
    bundle, version = os.environ["BUNDLE_ID"], os.environ["VERSION"]
    number = os.environ.get("BUILD", "").strip()
    dry = os.environ.get("DRY_RUN") == "1"

    app = api("GET", f"/apps?filter[bundleId]={bundle}")["data"][0]
    app_id = app["id"]
    app_ref = {"app": {"data": {"type": "apps", "id": app_id}}}

    versions = every(f"/apps/{app_id}/appStoreVersions?filter[platform]=IOS&limit=50")
    ver = next((v for v in versions if v["attributes"]["versionString"] == version), None)
    if ver and ver["attributes"]["appStoreState"] not in EDITABLE:
        sys.exit(f"::error::Version {version} is already {ver['attributes']['appStoreState']}")
    if not ver:
        other = next((v for v in versions if v["attributes"]["appStoreState"] in EDITABLE), None)
        if other:
            ver = api("PATCH", f"/appStoreVersions/{other['id']}", {"data": {
                "type": "appStoreVersions", "id": other["id"],
                "attributes": {"versionString": version}}})["data"]
            log(f"- Renamed the draft version {other['attributes']['versionString']} to {version}")
        else:
            ver = api("POST", "/appStoreVersions", {"data": {
                "type": "appStoreVersions",
                "attributes": {"platform": "IOS", "versionString": version},
                "relationships": app_ref}})["data"]
            log(f"- Created version {version}")
    else:
        log(f"- Using version {version} ({ver['attributes']['appStoreState']})")

    build = find_build(app_id, version, number)
    api("PATCH", f"/appStoreVersions/{ver['id']}/relationships/build",
        {"data": {"type": "builds", "id": build["id"]}})
    log(f"- Attached build {build['attributes']['version']}")

    locs = every(f"/appStoreVersions/{ver['id']}/appStoreVersionLocalizations?limit=200")
    for loc in locs:
        code = loc["attributes"]["locale"]
        if not (loc["attributes"].get("whatsNew") or "").strip():
            api("PATCH", f"/appStoreVersionLocalizations/{loc['id']}", {"data": {
                "type": "appStoreVersionLocalizations", "id": loc["id"],
                "attributes": {"whatsNew": whats_new(code)}}})
    log(f"- What's New filled in {len(locs)} languages")

    if dry:
        log("- DRY_RUN: not submitted")
        return

    subs = every(f"/reviewSubmissions?filter[app]={app_id}&filter[platform]=IOS&limit=20")
    sub = next((s for s in subs if s["attributes"]["state"] == "READY_FOR_REVIEW"), None)
    if not sub:
        sub = api("POST", "/reviewSubmissions", {"data": {
            "type": "reviewSubmissions", "attributes": {"platform": "IOS"},
            "relationships": app_ref}})["data"]
    items = every(f"/reviewSubmissions/{sub['id']}/items?limit=50")
    if not items:
        api("POST", "/reviewSubmissionItems", {"data": {
            "type": "reviewSubmissionItems",
            "relationships": {
                "reviewSubmission": {"data": {"type": "reviewSubmissions", "id": sub["id"]}},
                "appStoreVersion": {"data": {"type": "appStoreVersions", "id": ver["id"]}}}}})
    api("PATCH", f"/reviewSubmissions/{sub['id']}", {"data": {
        "type": "reviewSubmissions", "id": sub["id"], "attributes": {"submitted": True}}})
    log(f"### {app['attributes']['name']} {version} (build {build['attributes']['version']}) "
        f"отправлена на ревью")


if __name__ == "__main__":
    try:
        main()
    except RuntimeError as e:
        sys.exit(f"::error::{e}")
