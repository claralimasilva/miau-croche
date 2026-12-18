#!/usr/bin/env python3
"""Run with python3 + Pillow: check this mascot against icon mask safe areas.

The dark burgundy outlines identify the visible cat, yarn, and hook; the
background is deliberately excluded. Squircle is a conservative model for
rounded Apple tiles, not an emulation of SpringBoard.
"""

import json
import math
from pathlib import Path
import xml.etree.ElementTree as ET

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
ANDROID = ROOT / "android/app/src/main"
RES = ANDROID / "res"
ATTR = "{http://schemas.android.com/apk/res/android}"


def silhouette(path):
    with Image.open(path) as image:
        assert image.width == image.height, f"not square: {path}"
        points = []
        for index, (r, g, b) in enumerate(image.convert("RGB").get_flattened_data()):
            if max(r, g, b) < 145 and g < 100 and r > g + 13:
                x, y = index % image.width, index // image.width
                points.append((2 * (x + .5) / image.width - 1,
                               2 * (y + .5) / image.height - 1))
    assert points, f"mascot outline not detected: {path}"
    return points


def radius(points):
    return max(math.hypot(x, y) for x, y in points)


def main():
    app = ET.parse(ANDROID / "AndroidManifest.xml").find("application")
    assert app is not None and app.get(ATTR + "icon") == "@mipmap/miau_launcher"
    adaptive = ET.parse(RES / "mipmap-anydpi-v26/miau_launcher.xml")
    inset = adaptive.find("./foreground/inset")
    assert inset is not None and inset.get(ATTR + "drawable") == "@drawable/miau_croche_launcher"
    pad = float(inset.attrib[ATTR + "inset"].removesuffix("dp"))
    foreground_size = 108 - 2 * pad
    legacy = ET.parse(RES / "mipmap-anydpi/miau_launcher.xml").getroot()
    assert legacy.get(ATTR + "src") == "@drawable/miau_croche_launcher"
    launcher = silhouette(RES / "drawable-nodpi/miau_croche_launcher.webp")
    adaptive_radius = radius(launcher) * foreground_size / 2
    assert adaptive_radius < 33, f"launcher ink outside Android safe circle: {adaptive_radius:.2f}dp"
    assert radius(launcher) < 1, "legacy mascot clipped by circular launcher"

    manifest = json.loads((ROOT / "web/manifest.json").read_text())
    maskable = next(icon for icon in manifest["icons"] if icon["purpose"] == "maskable")
    mask_radius = radius(silhouette(ROOT / "web" / maskable["src"]))
    assert mask_radius < .8, f"mascot ink outside maskable safe circle: {mask_radius:.3f}"
    apple = silhouette(ROOT / "web/icons/apple-touch-icon.png")
    assert max(x**4 + y**4 for x, y in apple) < 1, "Apple rounded tile clips the mascot"

    # Sample the restored line near the center of each original interruption.
    # Convert landmarks from the canonical 512px art to normalized positions.
    landmarks = {
        "left ear": (100, 87),
        "left forearm": (109, 399),
        "heart curl": (437, 412),
    }
    variants = [(RES / "drawable-nodpi/miau_croche_launcher.webp", 1.0)]
    variants.extend(
        (ROOT / "web" / icon["src"], 330 / 512 if icon.get("purpose") == "maskable" else 1.0)
        for icon in [*manifest["icons"], {"src": "icons/apple-touch-icon.png"}]
    )
    for file, scale in variants:
        points = silhouette(file)
        for part, (x, y) in landmarks.items():
            x, y = scale * (2 * x / 512 - 1), scale * (2 * y / 512 - 1)
            assert any(abs(px - x) < .025 and abs(py - y) < .022 for px, py in points), (
                f"{file}: missing {part} outline"
            )

    # The status/tray glyph itself must not carry a painted pink background or
    # ring. Any colored container outside it belongs to the system.
    paw = ET.parse(RES / "drawable/ic_stat_paw.xml").getroot()
    notifications = (ANDROID / "kotlin/com/clara/miaucroche/CrochetNotifications.kt").read_text()
    assert ".setSmallIcon(R.drawable.ic_stat_paw)" in notifications
    assert ".setColor(" not in notifications and ".setLargeIcon(" not in notifications
    assert len(paw.findall("path")) == 5
    assert all(path.get(ATTR + "fillColor") == "#00000000"
               and path.get(ATTR + "strokeColor") == "#FFFFFFFF"
               for path in paw.findall("path"))
    print(f"Android safe radius {adaptive_radius:.2f}/33dp; PWA {mask_radius:.3f}/0.8; Apple and status glyph OK")


if __name__ == "__main__":
    main()
