#!/usr/bin/env python3
"""Draw GeoJSON FeatureCollection detections on an image (API result QA)."""
from __future__ import annotations

import argparse
import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

# Default: deploy/data/arial.ttf (next to sample tile assets)
_DEFAULT_FONT = Path(__file__).resolve().parent.parent / "data" / "arial.ttf"


def _load_font(path: Path | None):
    candidates = [path] if path else [_DEFAULT_FONT]
    for p in candidates:
        if p is None:
            continue
        p = Path(p)
        if p.is_file():
            try:
                return ImageFont.truetype(str(p), size=14)
            except OSError:
                continue
    try:
        return ImageFont.load_default()
    except Exception:
        return None


def _parse_args():
    p = argparse.ArgumentParser(description="Overlay GeoJSON detections on a raster image.")
    p.add_argument("--image", type=Path, required=True, help="Input image (e.g. tile.jpg)")
    p.add_argument("--geojson", type=Path, required=True, help="GeoJSON from /api/v1/process")
    p.add_argument("--output", type=Path, required=True, help="Output PNG/JPEG path")
    p.add_argument(
        "--font",
        type=Path,
        default=None,
        help=f"TTF for labels (default: {_DEFAULT_FONT} if present, else bitmap font)",
    )
    return p.parse_args()


def main():
    args = _parse_args()
    img = Image.open(args.image).convert("RGB")
    draw = ImageDraw.Draw(img)
    font = _load_font(args.font)

    with open(args.geojson, encoding="utf-8") as f:
        data = json.load(f)

    feats = data.get("features") or []
    for feat in feats:
        geom = feat.get("geometry") or {}
        props = feat.get("properties") or {}
        if geom.get("type") != "Polygon":
            continue
        coords = geom.get("coordinates") or []
        if not coords:
            continue
        ring = coords[0]
        flat = [(float(x), float(y)) for x, y in ring]
        if len(flat) < 2:
            continue
        draw.line(flat + [flat[0]], width=2, fill=(255, 60, 40))
        label = props.get("category", "?")
        conf = props.get("confidence", "")
        text = f"{label} {conf}"
        if flat and font:
            draw.text((flat[0][0] + 2, flat[0][1] + 2), str(text), fill=(255, 255, 0), font=font)

    args.output.parent.mkdir(parents=True, exist_ok=True)
    img.save(args.output)
    print(f"Wrote {args.output}")


if __name__ == "__main__":
    main()
