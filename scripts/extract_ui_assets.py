#!/usr/bin/env python3
from __future__ import annotations

import argparse
import json
import shutil
from datetime import datetime, timezone
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[1]
DEFAULT_INPUT = ROOT / "Sajda Prayer App Home Screen.png"
DEFAULT_OUTPUT = ROOT / "assets" / "ui"
DEFAULT_REFERENCE = ROOT / "design_reference" / "home_light_mode.png"

ASSET_SPECS = [
    {
        "id": "mosque_hero_scene",
        "category": "illustrations",
        "file": "illustrations/mosque_hero_scene.png",
        "box": (700, 310, 940, 545),
        "remove_bg": False,
        "feather": {"left": 62, "top": 22, "bottom": 20, "right": 0},
        "status": "verified",
        "used_in": ["PrayerHeroCard"],
        "notes": "Clean arch and mosque artwork, cropped below the baked location pill and feathered into the card.",
    },
    {
        "id": "streak_shield",
        "category": "illustrations",
        "file": "illustrations/streak_shield.png",
        "box": (80, 666, 246, 804),
        "remove_bg": True,
        "status": "verified",
        "used_in": ["StreakSummaryCard"],
        "notes": "Gold and emerald flame shield with the cream card background removed.",
    },
    {
        "id": "streak_leaves",
        "category": "decorations",
        "file": "decorations/streak_leaves.png",
        "box": (610, 715, 800, 805),
        "remove_bg": True,
        "status": "verified",
        "used_in": ["StreakSummaryCard"],
        "notes": "Faint mosque and leaf watermark from the streak card.",
    },
    {
        "id": "ayah_corner",
        "category": "decorations",
        "file": "decorations/ayah_corner.png",
        "box": (900, 1335, 956, 1392),
        "remove_bg": True,
        "status": "verified",
        "used_in": ["PremiumAyahCard"],
        "notes": "Bottom-right gold corner ornament; mirrored for the top-left corner.",
    },
    {
        "id": "leaves_bottom_left",
        "category": "decorations",
        "file": "decorations/leaves_bottom_left.png",
        "box": (0, 1395, 108, 1536),
        "remove_bg": True,
        "status": "verified",
        "used_in": ["HomeBackdrop"],
        "notes": "Olive leaf branch extracted from the lower-left page background.",
    },
    {
        "id": "leaves_bottom_right",
        "category": "decorations",
        "file": "decorations/leaves_bottom_right.png",
        "box": (940, 1380, 1024, 1536),
        "remove_bg": True,
        "status": "verified",
        "used_in": ["HomeBackdrop"],
        "notes": "Olive leaf branch extracted from the lower-right page background.",
    },
    {
        "id": "leaves_header_right",
        "category": "decorations",
        "file": "decorations/leaves_header_right.png",
        "box": (956, 145, 1024, 335),
        "remove_bg": True,
        "status": "verified",
        "used_in": ["HomeBackdrop"],
        "notes": "Narrow olive leaf sprig from the upper-right page background.",
    },
]

EXISTING_ASSETS = [
    {
        "id": "app_logo",
        "category": "illustrations",
        "file": "assets/app_logo.png",
        "method": "existing",
        "status": "existing",
        "used_in": ["HomeHeader"],
        "notes": "The reference logo is the existing app artwork clipped to a rounded square.",
    }
]

RECREATED_ASSETS = [
    {
        "id": "hero_islamic_pattern",
        "category": "patterns",
        "file": None,
        "method": "recreated",
        "status": "verified",
        "used_in": ["PrayerHeroCard"],
        "notes": "Flutter CustomPainter geometric star pattern.",
    },
    {
        "id": "page_skyline",
        "category": "decorations",
        "file": None,
        "method": "recreated",
        "status": "verified",
        "used_in": ["HomeBackdrop"],
        "notes": "Flutter CustomPainter mosque skyline.",
    },
    {
        "id": "quick_access_icons",
        "category": "icons",
        "file": None,
        "method": "recreated",
        "status": "verified",
        "used_in": ["QuickAccessCard"],
        "notes": "Material rounded icons for Quran, prayer times, Azkar, and Qibla.",
    },
    {
        "id": "language_chips",
        "category": "controls",
        "file": None,
        "method": "recreated",
        "status": "verified",
        "used_in": ["PremiumAyahCard"],
        "notes": "Existing ContentLanguageChips reused inside the Ayah card.",
    },
]


def border_median(image: Image.Image) -> tuple[int, int, int]:
    rgb = image.convert("RGB")
    w, h = rgb.size
    pixels = rgb.load()
    values: list[tuple[int, int, int]] = []
    step = max(1, (w + h) // 120)
    for x in range(0, w, step):
        values.append(pixels[x, 0])
        values.append(pixels[x, h - 1])
    for y in range(0, h, step):
        values.append(pixels[0, y])
        values.append(pixels[w - 1, y])
    channels = []
    for channel in range(3):
        ordered = sorted(pixel[channel] for pixel in values)
        channels.append(ordered[len(ordered) // 2])
    return channels[0], channels[1], channels[2]


def remove_background(
    image: Image.Image,
    background: tuple[int, int, int] | None,
    low: int = 14,
    high: int = 52,
) -> Image.Image:
    rgb = image.convert("RGB")
    bg = background or border_median(rgb)
    difference = ImageChops.difference(
        rgb, Image.new("RGB", rgb.size, bg)
    ).convert("L")
    alpha = difference.point(
        [
            0
            if value <= low
            else 255
            if value >= high
            else int((value - low) * 255 / (high - low))
            for value in range(256)
        ]
    )
    alpha = alpha.filter(ImageFilter.GaussianBlur(0.55))
    result = rgb.convert("RGBA")
    result.putalpha(alpha)
    bbox = result.getbbox()
    if bbox is None:
        return result
    pad = 2
    bbox = (
        max(0, bbox[0] - pad),
        max(0, bbox[1] - pad),
        min(result.width, bbox[2] + pad),
        min(result.height, bbox[3] + pad),
    )
    return result.crop(bbox)


def feather_edges(
    image: Image.Image,
    left: int,
    top: int,
    bottom: int,
    right: int,
) -> Image.Image:
    result = image.convert("RGBA")
    alpha = Image.new("L", result.size, 255)
    pixels = alpha.load()
    width, height = result.size
    for y in range(height):
        for x in range(width):
            value = 255
            if left > 0 and x < left:
                value = min(value, int(255 * x / left))
            if right > 0 and x >= width - right:
                value = min(value, int(255 * (width - x - 1) / right))
            if top > 0 and y < top:
                value = min(value, int(255 * y / top))
            if bottom > 0 and y >= height - bottom:
                value = min(value, int(255 * (height - y - 1) / bottom))
            pixels[x, y] = value
    alpha = alpha.filter(ImageFilter.GaussianBlur(1.2))
    result.putalpha(alpha)
    return result


def load_font(size: int) -> ImageFont.ImageFont:
    for name in ("arial.ttf", "segoeui.ttf", "DejaVuSans.ttf"):
        try:
            return ImageFont.truetype(name, size)
        except OSError:
            continue
    return ImageFont.load_default(size=size)


def checkerboard(size: tuple[int, int], cell: int = 14) -> Image.Image:
    board = Image.new("RGB", size, (248, 248, 248))
    draw = ImageDraw.Draw(board)
    for y in range(0, size[1], cell):
        for x in range(0, size[0], cell):
            if (x // cell + y // cell) % 2:
                draw.rectangle(
                    (x, y, x + cell - 1, y + cell - 1), fill=(226, 230, 232)
                )
    return board


def fit_thumbnail(image: Image.Image, width: int, height: int) -> Image.Image:
    copy = image.copy()
    copy.thumbnail((width, height), Image.Resampling.LANCZOS)
    return copy


def build_contact_sheet(records: list[dict], path: Path, output_root: Path) -> None:
    columns = 4
    cell_width = 270
    cell_height = 300
    rows = max(1, (len(records) + columns - 1) // columns)
    sheet = Image.new("RGB", (columns * cell_width, rows * cell_height), (255, 252, 245))
    draw = ImageDraw.Draw(sheet)
    title_font = load_font(16)
    meta_font = load_font(12)
    for index, record in enumerate(records):
        image_path = output_root / record["file"]
        with Image.open(image_path) as source:
            image = source.convert("RGBA")
        board = checkerboard((cell_width - 30, 190)).convert("RGBA")
        thumb = fit_thumbnail(image, cell_width - 44, 170)
        offset = ((board.width - thumb.width) // 2, (board.height - thumb.height) // 2)
        board.alpha_composite(thumb, offset)
        column = index % columns
        row = index // columns
        x = column * cell_width + 15
        y = row * cell_height + 15
        sheet.paste(board.convert("RGB"), (x, y))
        draw.text((x, y + 198), record["id"], fill=(30, 43, 58), font=title_font)
        size = record["size"]
        draw.text(
            (x, y + 220),
            f'{size[0]}x{size[1]} | {record["method"]} | {record["status"]}',
            fill=(100, 110, 120),
            font=meta_font,
        )
        notes = record.get("notes", "")
        if notes:
            draw.text((x, y + 238), notes[:48], fill=(120, 128, 136), font=meta_font)
    path.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(path, optimize=True)


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--input", type=Path, default=DEFAULT_INPUT)
    parser.add_argument("--output", type=Path, default=DEFAULT_OUTPUT)
    parser.add_argument("--reference", type=Path, default=DEFAULT_REFERENCE)
    parser.add_argument("--dry-run", action="store_true")
    args = parser.parse_args()

    if not args.input.exists():
        raise SystemExit(f"Reference image not found: {args.input}")

    with Image.open(args.input) as source:
        reference = source.convert("RGB")
    if reference.width < 900 or reference.height < 1300:
        raise SystemExit(
            f"Unexpected reference size {reference.size}; expected a tall mobile mockup."
        )

    for category in ("icons", "illustrations", "decorations", "patterns", "previews"):
        (args.output / category).mkdir(parents=True, exist_ok=True)
    args.reference.parent.mkdir(parents=True, exist_ok=True)
    if args.input.resolve() != args.reference.resolve():
        shutil.copyfile(args.input, args.reference)

    records: list[dict] = []
    for spec in ASSET_SPECS:
        box = spec["box"]
        crop = reference.crop(box).convert("RGBA")
        method = "crop"
        if spec["remove_bg"]:
            crop = remove_background(crop, None)
            method = "crop+chroma"
        feather = spec.get("feather")
        if feather:
            crop = feather_edges(
                crop,
                left=feather["left"],
                top=feather["top"],
                bottom=feather["bottom"],
                right=feather["right"],
            )
            method = "crop+feather"
        destination = args.output / spec["file"]
        if not args.dry_run:
            destination.parent.mkdir(parents=True, exist_ok=True)
            crop.save(destination, optimize=True)
        records.append(
            {
                "id": spec["id"],
                "category": spec["category"],
                "file": spec["file"],
                "source_box": list(box),
                "size": [crop.width, crop.height],
                "method": method,
                "status": spec["status"],
                "used_in": spec["used_in"],
                "notes": spec["notes"],
            }
        )

    contact_sheet = args.output / "previews" / "asset_contact_sheet.png"
    if not args.dry_run:
        build_contact_sheet(records, contact_sheet, args.output)

    manifest = {
        "generated_by": "scripts/extract_ui_assets.py",
        "generated_at_utc": datetime.now(timezone.utc).isoformat(),
        "source": str(args.input.relative_to(ROOT)).replace("\\", "/"),
        "reference_copy": str(args.reference.relative_to(ROOT)).replace("\\", "/"),
        "source_size": [reference.width, reference.height],
        "contact_sheet": str(contact_sheet.relative_to(ROOT)).replace("\\", "/"),
        "assets": records,
        "existing_assets": EXISTING_ASSETS,
        "recreated_assets": RECREATED_ASSETS,
    }
    if not args.dry_run:
        manifest_path = args.output / "manifest.json"
        manifest_path.write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
        print(f"Wrote {len(records)} assets and {manifest_path}")
    else:
        print(json.dumps(manifest, indent=2))


if __name__ == "__main__":
    main()
