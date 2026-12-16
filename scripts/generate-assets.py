#!/usr/bin/env python3
"""Generate the Blox asset catalog artwork (app icon + colors).

Idempotent: safe to re-run. Requires Pillow.
"""
from __future__ import annotations

import json
import os

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ASSETS = os.path.join(ROOT, "Blox", "Resources", "Assets.xcassets")
FONT = os.path.join(ROOT, "Blox", "Resources", "BuilderSans-ExtraBold.otf")

BLUE = (0, 162, 255)
SIZE = 1024


def lerp(a: tuple[int, int, int], b: tuple[int, int, int], t: float) -> tuple[int, int, int]:
    return tuple(round(x + (y - x) * t) for x, y in zip(a, b))


def make_icon() -> Image.Image:
    top = (36, 36, 43)
    bottom = (8, 8, 10)
    img = Image.new("RGB", (SIZE, SIZE), bottom)
    px = img.load()
    for y in range(SIZE):
        color = lerp(top, bottom, y / (SIZE - 1))
        for x in range(SIZE):
            px[x, y] = color

    # Soft blue glow behind the mark.
    glow = Image.new("L", (SIZE, SIZE), 0)
    gdraw = ImageDraw.Draw(glow)
    gdraw.ellipse((150, 210, 880, 900), fill=120)
    glow = glow.filter(ImageFilter.GaussianBlur(160))
    blue_layer = Image.new("RGB", (SIZE, SIZE), (24, 60, 110))
    img = Image.composite(blue_layer, img, glow.point(lambda v: int(v * 0.55)))
    # Re-apply the gradient edges over the glow so the icon stays anchored.
    edge = Image.new("L", (SIZE, SIZE), 0)
    edraw = ImageDraw.Draw(edge)
    edraw.rectangle((0, 0, SIZE, SIZE), fill=90)
    edraw.ellipse((120, 180, 910, 930), fill=0)
    edge = edge.filter(ImageFilter.GaussianBlur(70))
    img = Image.composite(Image.new("RGB", (SIZE, SIZE), bottom), img, edge.point(lambda v: int(v * 0.35)))

    draw = ImageDraw.Draw(img, "RGBA")

    # Subtle rounded frame.
    draw.rounded_rectangle((40, 40, SIZE - 40, SIZE - 40), radius=200, outline=(255, 255, 255, 26), width=6)

    font = ImageFont.truetype(FONT, 680)
    mark = "B"
    bbox = draw.textbbox((0, 0), mark, font=font)
    mw = bbox[2] - bbox[0]
    mh = bbox[3] - bbox[1]
    dot_size = 128
    gap = 24
    total = mw + gap + dot_size
    x = (SIZE - total) / 2 - bbox[0]
    y = (SIZE - mh) / 2 - bbox[1] - 12

    # Soft shadow under the letter.
    shadow = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    sdraw = ImageDraw.Draw(shadow)
    sdraw.text((x + 10, y + 18), mark, font=font, fill=(0, 0, 0, 150))
    shadow = shadow.filter(ImageFilter.GaussianBlur(26))
    img = Image.alpha_composite(img.convert("RGBA"), shadow)

    draw = ImageDraw.Draw(img, "RGBA")
    draw.text((x, y), mark, font=font, fill=(255, 255, 255, 255))

    # Blue period, aligned to the baseline.
    dot_x = x + mw + gap
    dot_y = y + mh - dot_size + 6
    draw.ellipse((dot_x, dot_y, dot_x + dot_size, dot_y + dot_size), fill=BLUE + (255,))

    return img.convert("RGB")


def component(hex_byte: str) -> str:
    return f"{int(hex_byte, 16) / 255:.3f}"


def write_json(path: str, payload: dict) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8") as handle:
        json.dump(payload, handle, indent=2)
        handle.write("\n")


def colorset(name: str, light_hex: str, dark_hex: str) -> None:
    payload = {
        "colors": [
            {
                "color": {
                    "color-space": "srgb",
                    "components": {
                        "alpha": "1.000",
                        "red": component(light_hex[1:3]),
                        "green": component(light_hex[3:5]),
                        "blue": component(light_hex[5:7]),
                    },
                },
                "idiom": "universal",
            },
            {
                "color": {
                    "color-space": "srgb",
                    "components": {
                        "alpha": "1.000",
                        "red": component(dark_hex[1:3]),
                        "green": component(dark_hex[3:5]),
                        "blue": component(dark_hex[5:7]),
                    },
                },
                "idiom": "universal",
                "appearances": [{"appearance": "luminosity", "value": "dark"}],
            },
        ],
        "info": {"author": "xcode", "version": 1},
    }
    write_json(os.path.join(ASSETS, f"{name}.colorset", "Contents.json"), payload)


def main() -> None:
    write_json(
        os.path.join(ASSETS, "Contents.json"),
        {"info": {"author": "xcode", "version": 1}},
    )

    icon_dir = os.path.join(ASSETS, "AppIcon.appiconset")
    os.makedirs(icon_dir, exist_ok=True)
    icon = make_icon()
    icon.save(os.path.join(icon_dir, "AppIcon-1024.png"), "PNG")
    write_json(
        os.path.join(icon_dir, "Contents.json"),
        {
            "images": [
                {
                    "filename": "AppIcon-1024.png",
                    "idiom": "universal",
                    "platform": "ios",
                    "size": "1024x1024",
                }
            ],
            "info": {"author": "xcode", "version": 1},
        },
    )

    colorset("AccentColor", "#00A2FF", "#00A2FF")
    colorset("LaunchBackground", "#F7F7F8", "#0B0B0C")
    colorset("BrandBlue", "#00A2FF", "#3FB8FF")
    colorset("BrandInk", "#101012", "#F6F6F8")

    print("Wrote assets to", ASSETS)


if __name__ == "__main__":
    main()
