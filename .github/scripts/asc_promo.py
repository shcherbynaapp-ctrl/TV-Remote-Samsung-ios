#!/usr/bin/env python3
"""Puts the promo pictures on the App Store page: the product page header
(appstore/promo/header.png, 3840x1646, one picture for every language) and
the search results picture (appstore/promo/search/<locale>.png or .jpg, 3840x2560).

Steps (App Store Connect asset library):
  1. upload each picture to the app's asset library,
  2. wait until Apple has processed it,
  3. on each chosen language of the version being prepared, remove the old
     picture of the same kind and place the new one.
The pictures then go through App Review together with the version.

Environment: ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_P8 (secrets), BUNDLE_ID,
LOCALES (comma-separated App Store codes, e.g. "en-US"; "all" = every language
that has a search picture), WHAT ("both", "header" or "search").
"""
import os
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from asc_store_texts import EDITABLE, api, every  # same login and request helpers
from asc_screenshots import put_file

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "appstore", "promo")
HEADER = "PRODUCT_PAGE_HEADER_ASSET"
SEARCH = "APP_STORE_SEARCH_RESULTS_ASSET"
lines = []


def log(text):
    print(text, flush=True)
    lines.append(text)


def upload(library, path):
    made = api("POST", "/appAssetLibraryImages", {"data": {
        "type": "appAssetLibraryImages",
        "attributes": {"fileName": os.path.basename(path), "fileSize": os.path.getsize(path),
                       "category": "CREATIVE_ASSETS"},
        "relationships": {"assetLibrary": {"data": {"type": library["type"], "id": library["id"]}}}}})["data"]
    put_file(path, made["attributes"]["uploadOperations"])
    api("PATCH", f"/appAssetLibraryImages/{made['id']}", {"data": {
        "type": "appAssetLibraryImages", "id": made["id"], "attributes": {"uploaded": True}}})
    state = ""
    for _ in range(60):
        attrs = api("GET", f"/appAssetLibraryImages/{made['id']}")["data"]["attributes"]
        state = attrs.get("state") or attrs.get("assetDeliveryState", {}).get("state", "")
        if state not in ("AWAITING_UPLOAD", "UPLOAD_COMPLETE", "PROCESSING", ""):
            break
        time.sleep(5)
    if "FAIL" in state or "ERROR" in state:
        raise RuntimeError(f"{os.path.basename(path)}: Apple did not accept the picture ({state}: {attrs})")
    log(f"- ✓ загружено {os.path.basename(path)} ({state})")
    return made["id"]


def place(loc_id, kind, image_id):
    try:
        old = every(f"/appStoreVersionLocalizations/{loc_id}/placements?limit=50")
    except RuntimeError as e:
        old = []
        print(f"  (could not list old placements: {e})")
    for p in old:
        if p.get("attributes", {}).get("placementType") == kind:
            api("DELETE", f"/appAssetLibraryPlacements/{p['id']}")
    api("POST", "/appAssetLibraryPlacements", {"data": {
        "type": "appAssetLibraryPlacements",
        "attributes": {"placementType": kind},
        "relationships": {
            "appStoreVersionLocalization": {"data": {"type": "appStoreVersionLocalizations", "id": loc_id}},
            "image": {"data": {"type": "appAssetLibraryImages", "id": image_id}}}}})


def main():
    what = os.environ.get("WHAT", "both")
    wanted = os.environ.get("LOCALES", "en-US").strip()
    app = api("GET", f"/apps?filter[bundleId]={os.environ['BUNDLE_ID']}")["data"][0]["id"]
    versions = every(f"/apps/{app}/appStoreVersions?filter[platform]=IOS&limit=20")
    version = next((v for v in versions if v["attributes"]["appStoreState"] in EDITABLE), versions[0])
    log(f"Версия {version['attributes']['versionString']}: {version['attributes']['appStoreState']}")
    search_dir = os.path.join(ROOT, "search")
    locs = {l["attributes"]["locale"]: l["id"] for l in
            every(f"/appStoreVersions/{version['id']}/appStoreVersionLocalizations?limit=200")}
    searchable = sorted(f[:-4] for f in os.listdir(search_dir) if f.endswith((".png", ".jpg"))) if os.path.isdir(search_dir) else []
    # "all": every language of the version that has a picture (a language can have
    # several codes, e.g. ar-SA / ar; only the one the version uses is taken).
    codes = [c for c in searchable if c in locs] if wanted == "all" else \
        [c.strip() for c in wanted.split(",") if c.strip()]

    library = api("GET", f"/apps/{app}/assetLibrary")["data"]
    problems = []

    header_id = None
    if what in ("both", "header"):
        header_id = upload(library, os.path.join(ROOT, "header.png"))
    for code in codes:
        if code not in locs:
            problems.append(f"{code}: в версии нет такого языка")
            continue
        try:
            if header_id:
                place(locs[code], HEADER, header_id)
                log(f"- ✓ {code}: header")
            if what in ("both", "search"):
                path = next((os.path.join(search_dir, f"{code}{ext}") for ext in (".png", ".jpg")
                             if os.path.exists(os.path.join(search_dir, f"{code}{ext}"))), None)
                if not path:
                    problems.append(f"{code}: нет файла search/{code}.png или .jpg")
                    continue
                place(locs[code], SEARCH, upload(library, path))
                log(f"- ✓ {code}: search results")
        except RuntimeError as e:
            problems.append(f"{code}: {e}")

    if problems:
        log("")
        log("### Не получилось")
        for p in problems:
            log(f"- ✗ {p}")
    if os.environ.get("GITHUB_STEP_SUMMARY"):
        with open(os.environ["GITHUB_STEP_SUMMARY"], "a", encoding="utf-8") as f:
            f.write("## Промо-картинки\n\n" + "\n".join(lines) + "\n")
    if problems:
        sys.exit(1)


if __name__ == "__main__":
    main()
