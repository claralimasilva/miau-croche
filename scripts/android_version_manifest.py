"""Generate metadata only for a stable Miau Croche APK."""
import argparse
import json
import re
from pathlib import Path

APP = "miau-croche"
APK = f"{APP}.apk"
ROOT = "https://github.com/claralimasilva/miau-croche/releases/download/"
TAG = re.compile(r"v[0-9]{1,9}\.[0-9]{1,9}\.[0-9]{1,9}")
DEFAULT_NOTES = "Melhorias de estabilidade e manutenção do Miau Crochê."


def create(tag, notes, checksum, version_code=0):
    if not TAG.fullmatch(tag):
        raise ValueError("Invalid stable tag")
    fields = checksum.strip().split()
    if not fields or not re.fullmatch(r"[a-fA-F0-9]{64}", fields[0]):
        raise ValueError("Invalid APK checksum")
    if not 0 <= version_code <= 2147483647:
        raise ValueError("Invalid Android versionCode")
    url = f"{ROOT}{tag}/{APK}"
    return {
        "schema": 1, "app": APP, "tag": tag, "versionCode": version_code,
        "apkUrl": url, "checksumUrl": url + ".sha256",
        "sha256": fields[0].lower(), "notes": (notes.strip() or DEFAULT_NOTES)[:16000],
    }


def published(pages):
    candidates = []
    for page in pages:
        for release in page:
            tag = release.get("tag_name") or ""
            if release.get("draft") or release.get("prerelease") or not TAG.fullmatch(tag):
                continue
            if not release.get("published_at"):
                continue
            assets = {a["name"]: a for a in release.get("assets", [])}

            def present(name):
                asset = assets.get(name, {})
                return (asset.get("browser_download_url") == f"{ROOT}{tag}/{name}"
                        and asset.get("state") == "uploaded"
                        and asset.get("size", 0) > 0)

            if present(APK) and present(APK + ".sha256"):
                candidates.append((tuple(map(int, tag[1:].split("."))), release))
    if not candidates:
        raise ValueError("No published stable Android release with APK and checksum")
    return max(candidates, key=lambda item: item[0])[1]


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("mode", choices=["create", "published", "verify"])
    parser.add_argument("--tag")
    parser.add_argument("--notes", type=Path)
    parser.add_argument("--checksum", type=Path)
    parser.add_argument("--version-code", type=int, default=0)
    parser.add_argument("--releases", type=Path)
    parser.add_argument("--manifest", type=Path)
    parser.add_argument("--output", required=True, type=Path)
    args = parser.parse_args()
    if args.mode == "published":
        data = published(json.loads(args.releases.read_text(encoding="utf-8")))
    elif args.mode == "verify":
        release = json.loads(args.releases.read_text(encoding="utf-8"))
        data = json.loads(args.manifest.read_text(encoding="utf-8"))
        expected = create(release["tag_name"], data["notes"],
                          args.checksum.read_text(encoding="utf-8"), data["versionCode"])
        if data != expected:
            raise ValueError("Release manifest does not match its APK checksum or identity")
        apk = next(a for a in release["assets"] if a["name"] == APK)
        if apk.get("digest") and apk["digest"] != "sha256:" + data["sha256"]:
            raise ValueError("GitHub APK digest does not match manifest")
    else:
        data = create(args.tag, args.notes.read_text(encoding="utf-8"),
                      args.checksum.read_text(encoding="utf-8"), args.version_code)
    args.output.write_text(json.dumps(data, ensure_ascii=False) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
