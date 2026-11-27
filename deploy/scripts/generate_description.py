#!/usr/bin/env python3
"""Generate deploy/app/description.json from a published training config.json (Geo Process describe payload)."""

from __future__ import annotations

import argparse
import json
import os
import sys
from pathlib import Path
from typing import Any, Dict, List, Mapping, Optional

# Repo root on path for oriented_det
_REPO_ROOT = Path(__file__).resolve().parent.parent.parent
if str(_REPO_ROOT) not in sys.path:
    sys.path.insert(0, str(_REPO_ROOT))

from oriented_det.data.dota_classes import DOTA_V1_CLASS_SET  # noqa: E402


# Stable Geo Process API fragments. tile_size.optimal and overlap_size are
# replaced from the published config in _apply_config_requirements.
# resolution is metres per pixel on the request, not a training field.
_GEO_PROCESS_STATIC: Dict[str, Any] = {
    "family": "object-detection",
    "requirements": {
        "tile_size": {"optimal": 1024, "min": 64, "max": 4096},
        "resolution": {"optimal": 0.5, "min": 0.1, "max": 2.0},
        "overlap_size": 200,
        "number_of_images": 1,
        "apply_fusion": "SELECT_BASED_ON_AREA",
        "max_concurrent_requests": 1,
        "duration_estimate": 120,
        "supported_image_type": [
            {
                "bit_depth": 8,
                "bands": ["R", "G", "B"],
                "format": "JPG",
                "processing": "DISPLAY",
            }
        ],
        "metadata": [],
        "regions": ["WORLD"],
    },
    "resources": {
        "gpu_enabled": True,
        "cpu_enabled": True,
        "cpu": 2,
        "ram": 1048576,
        "ram_gpu": 11534336,
        "max_batch_size": 10,
    },
    "input": {
        "$schema": "http://json-schema.org/draft-06/schema#",
        "description": "Geo Process API input schema for tile object detection",
        "type": "object",
        "required": ["resolution", "tiles"],
        "properties": {
            "resolution": {
                "description": "Ground resolution in metres per pixel",
                "type": "float",
                "example": 0.5,
            },
            "tiles": {
                "description": "Array of base64-encoded images (JPEG or PNG)",
                "type": "array",
                "items": {"type": "string", "format": "base64"},
            },
        },
    },
    "output": {
        "description": (
            "Tile object detection GeoJSON. Root element is a FeatureCollection. "
            "Geometry uses (0,0) at the top-left of the tile. "
            "Properties include category, confidence, length and width in metres when resolution is provided."
        ),
        "format": "application/geo+json",
        "content": {"$ref": "#/definitions/asGeoJSON"},
    },
    "asynchronous": False,
    "_links": {
        "describe": {"href": "/api/v1/describe"},
        "execution": {"href": "/api/v1/process"},
        "healthcheck": {"href": "/api/v1/health"},
    },
    "definitions": {
        "asGeoJSON": {
            "description": "A GeoJSON FeatureCollection returning the results of the process service.",
            "type": "object",
            "properties": {
                "type": {"type": "string", "enum": ["FeatureCollection"]},
                "features": {
                    "type": "array",
                    "items": {"$ref": "#/definitions/Detection"},
                },
            },
        },
        "Detection": {
            "type": "object",
            "description": "A GeoJSON feature indicating one detection made by the process service.",
            "required": ["geometry", "properties"],
            "properties": {
                "geometry": {"$ref": "#/definitions/Geometry"},
                "properties": {
                    "type": "object",
                    "description": (
                        "Detection attributes (oriented-det uses category and confidence; length/width in metres)."
                    ),
                    "properties": {
                        "category": {"type": "string", "description": "Class label for the detection."},
                        "confidence": {
                            "type": "number",
                            "description": "Score between 0.0 and 1.0.",
                            "example": 0.7,
                        },
                        "tags": {"type": "array", "items": {"type": "string"}},
                        "confidence_per_tag": {
                            "type": "array",
                            "items": {
                                "type": "array",
                                "items": {
                                    "oneOf": [{"type": "string"}, {"type": "number"}],
                                },
                            },
                        },
                        "length": {
                            "description": "Length of the detected object in metres (if applicable).",
                            "type": "number",
                        },
                        "width": {
                            "description": "Width of the detected object in metres (if applicable).",
                            "type": "number",
                        },
                        "area": {
                            "description": "Surface of the detected object in squared metres.",
                            "type": "number",
                        },
                        "heading": {
                            "description": "Heading of the detected object in degrees from the North (if applicable).",
                            "type": "number",
                        },
                        "height": {
                            "description": "Height of the detected object in metres (if applicable).",
                            "type": "number",
                        },
                    },
                },
            },
        },
        "Geometry": {
            "type": "object",
            "description": "GeoJSON feature",
            "required": ["type"],
            "externalDocs": {"url": "http://geojson.org/geojson-spec.html#geometry-objects"},
            "properties": {
                "type": {
                    "type": "string",
                    "enum": ["Polygon"],
                    "description": (
                        "The geometry types supported in the output. Currently only polygons are supported."
                    ),
                }
            },
        },
    },
}


def extract_class_names(cfg: Mapping[str, Any]) -> List[str]:
    raw = cfg.get("class_names")
    if raw and isinstance(raw, list):
        out = [str(x) for x in raw]
        if not out:
            raise ValueError("class_names is empty")
        return out
    cm = cfg.get("class_map")
    if cm and isinstance(cm, dict):
        pairs: List[tuple[int, str]] = []
        for k, v in cm.items():
            try:
                pairs.append((int(v), str(k)))
            except (TypeError, ValueError):
                continue
        if pairs:
            pairs.sort(key=lambda x: x[0])
            return [k for _, k in pairs]
        return sorted(str(k) for k in cm.keys())
    raise ValueError("config must contain non-empty class_names or class_map")


def detect_tier(class_names: List[str], dataset_format: Optional[str]) -> str:
    fmt = (dataset_format or "dota").lower()
    s = frozenset(class_names)
    if fmt == "airbus_playground":
        return "airbus_playground"
    if s == DOTA_V1_CLASS_SET:
        return "dota_v1_full"
    if fmt == "dota":
        return "dota_subset"
    return "generic"


def _keywords(class_names: List[str], model_type: str) -> str:
    tail = ", ".join(class_names[:6])
    if len(class_names) > 6:
        tail += ", ..."
    return (
        f"oriented-det, {model_type}, object-detection, GeoJSON, satellite, "
        f"{tail}"
    )


def _version_from_config(cfg: Mapping[str, Any]) -> str:
    ovr = cfg.get("experiment_timestamp")
    if isinstance(ovr, str) and ovr.strip():
        # Compact local version suffix (not strict semver — registry-specific)
        return f"1.0.0+{ovr.strip().replace('/', '-')}"
    return "0.1.0"


def build_description_document(
    cfg: Mapping[str, Any],
    *,
    tier: str,
    class_names: List[str],
) -> Dict[str, Any]:
    model_type = str(cfg.get("model_type", "oriented-det"))
    ds = cfg.get("dataset") or {}
    dataset_format = ds.get("format") if isinstance(ds, dict) else None

    cls_join = ", ".join(class_names)
    exp_ts = cfg.get("experiment_timestamp")

    if tier == "dota_v1_full":
        title = "DOTA v1.0 oriented object detection (15 classes)"
        description = (
            "oriented-det inference for DOTA v1.0–style oriented bounding boxes in RGB satellite/aerial tiles. "
            "Trained categories match the standard 15 DOTA classes (plane, ship, vehicles, sports fields, etc.). "
            f"Model type: {model_type}. "
            "Output is a GeoJSON FeatureCollection with polygon footprints, category, confidence, "
            "and length/width in metres from the request resolution. "
        )
        if exp_ts:
            description += f"Training run: {exp_ts}. "
        disclaimer = (
            "Performance depends on resolution, overlap, and domain shift versus DOTA. "
            "GPU recommended; CPU is supported but slower. Metrics depend on the published checkpoint."
        )
    elif tier == "dota_subset":
        title = "DOTA-style oriented detection (subset of classes)"
        description = (
            f"oriented-det inference trained on a DOTA-format dataset with {len(class_names)} foreground classes: "
            f"{cls_join}. "
            f"Model type: {model_type}. "
            "Output is GeoJSON with oriented boxes as polygons, category, confidence, and length/width in metres. "
        )
        if exp_ts:
            description += f"Training run: {exp_ts}. "
        disclaimer = (
            "This is a class subset of DOTA-style data—not necessarily the full 15 official categories. "
            "GPU recommended; CPU supported. Metrics depend on the published checkpoint."
        )
    elif tier == "airbus_playground":
        title = "Custom CSV oriented detection"
        description = (
            f"oriented-det inference for a CSV tile dataset ({len(class_names)} classes: {cls_join}). "
            f"Model type: {model_type}. "
            "Output is GeoJSON FeatureCollection with polygon footprints and per-class scores. "
        )
        if exp_ts:
            description += f"Training run: {exp_ts}. "
        disclaimer = (
            "Classes and imagery domain follow the training CSV/split; performance may not transfer to other sensors. "
            "GPU recommended; CPU supported."
        )
    else:
        title = f"oriented-det — {model_type}"
        description = (
            f"Generic oriented object detection ({len(class_names)} classes: {cls_join}). "
            f"Dataset format: {dataset_format or 'unknown'}. "
            "GeoJSON output with category, confidence, length/width in metres. "
        )
        if exp_ts:
            description += f"Training run: {exp_ts}. "
        disclaimer = (
            "Review class names and training config for domain fit. GPU recommended; CPU supported."
        )

    doc: Dict[str, Any] = {
        "name": "oriented-det/inference",
        "title": title,
        "version": _version_from_config(cfg),
        "description": description.strip(),
        "keywords": _keywords(class_names, model_type),
        "capabilities": {
            "disclaimer": disclaimer,
            "tags": list(class_names),
        },
    }
    _deep_merge_dict(doc, json.loads(json.dumps(_GEO_PROCESS_STATIC)))
    _apply_config_requirements(doc, cfg)
    return doc


def _canvas_side(value: Any) -> Optional[int]:
    """Square side of preprocessing.target_size. A pair uses the longer side."""
    if isinstance(value, bool) or value is None:
        return None
    if isinstance(value, (int, float)):
        return int(value)
    if isinstance(value, (list, tuple)):
        sides = [int(v) for v in value if isinstance(v, (int, float)) and not isinstance(v, bool)]
        if sides:
            return max(sides)
    return None


def _apply_config_requirements(doc: Dict[str, Any], cfg: Mapping[str, Any]) -> None:
    """Fill describe requirements from the published recipe.

    overlap_size is production.overlap_pixels (inference window). When that
    field is null the runtime uses 200, which is the static default.
    tile_size.optimal is preprocessing.target_size, the canvas
    production.stick_to_model_canvas keeps. Resolution stays the API range:
    each request sends its own metres per pixel.
    """
    requirements = doc.setdefault("requirements", {})
    production = cfg.get("production") if isinstance(cfg.get("production"), Mapping) else {}
    preprocessing = cfg.get("preprocessing") if isinstance(cfg.get("preprocessing"), Mapping) else {}

    overlap = production.get("overlap_pixels") if isinstance(production, Mapping) else None
    if isinstance(overlap, (int, float)) and not isinstance(overlap, bool):
        requirements["overlap_size"] = int(overlap)

    side = _canvas_side(preprocessing.get("target_size") if isinstance(preprocessing, Mapping) else None)
    if side is None:
        return
    tile_size = requirements.get("tile_size")
    if not isinstance(tile_size, dict):
        tile_size = {"min": 64, "max": 4096}
        requirements["tile_size"] = tile_size
    tile_size["optimal"] = side


def _deep_merge_dict(base: Dict[str, Any], overlay: Mapping[str, Any]) -> None:
    for k, v in overlay.items():
        if (
            k in base
            and isinstance(base[k], dict)
            and isinstance(v, Mapping)
        ):
            _deep_merge_dict(base[k], v)  # type: ignore[arg-type]
        else:
            base[k] = v  # type: ignore[assignment]


def load_overrides(path: Path) -> Dict[str, Any]:
    if not path.is_file():
        return {}
    with path.open(encoding="utf-8") as f:
        data = json.load(f)
    return data if isinstance(data, dict) else {}


def _strip_reserved_override_keys(overrides: Dict[str, Any]) -> Dict[str, Any]:
    """Remove keys owned by the deploy Makefile / generator (ignore if present in JSON)."""
    out = dict(overrides)
    out.pop("version", None)
    out.pop("name", None)
    return out


def _prioritize_description_dict(desc: Mapping[str, Any]) -> Dict[str, Any]:
    """Put identity/contact fields right after version so they are visible in partial JSON views."""
    order_first = (
        "name",
        "title",
        "version",
        "author",
        "organization",
        "email",
        "copyright",
    )
    seen: set[str] = set()
    out: Dict[str, Any] = {}
    for k in order_first:
        if k in desc:
            out[k] = desc[k]
            seen.add(k)
    for k, v in desc.items():
        if k not in seen:
            out[k] = v
    return out


def generate(
    config_path: Path,
    out_path: Path,
    overrides_path: Optional[Path] = None,
    *,
    image_ref: Optional[str] = None,
    deploy_version: Optional[str] = None,
) -> Dict[str, Any]:
    with config_path.open(encoding="utf-8") as f:
        cfg = json.load(f)
    if not isinstance(cfg, dict):
        raise ValueError("config must be a JSON object")

    class_names = extract_class_names(cfg)
    ds = cfg.get("dataset") if isinstance(cfg.get("dataset"), dict) else {}
    dataset_format = ds.get("format") if isinstance(ds, dict) else None
    tier = detect_tier(class_names, str(dataset_format) if dataset_format is not None else None)

    doc = build_description_document(cfg, tier=tier, class_names=class_names)
    doc["_publish_tier"] = tier
    doc["_publish_class_count"] = len(class_names)

    if overrides_path:
        raw_ovr = load_overrides(overrides_path)
        _deep_merge_dict(doc, _strip_reserved_override_keys(raw_ovr))

    # Registry / image id and release version from Makefile — after overrides (canonical publish).
    if image_ref and str(image_ref).strip():
        doc["name"] = str(image_ref).strip()
    if deploy_version and str(deploy_version).strip():
        doc["version"] = str(deploy_version).strip()

    # Remove internal keys before writing (optional: keep for debugging — strip for clean API)
    out_doc = {k: v for k, v in doc.items() if not str(k).startswith("_publish")}
    out_doc = _prioritize_description_dict(out_doc)
    out_path.parent.mkdir(parents=True, exist_ok=True)
    with out_path.open("w", encoding="utf-8") as f:
        json.dump(out_doc, f, indent=2, ensure_ascii=False)
        f.write("\n")

    return {"tier": tier, "class_count": len(class_names), "out": str(out_path)}


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument(
        "--repo-root",
        type=Path,
        default=_REPO_ROOT,
        help="Repository root (default: inferred from script location)",
    )
    ap.add_argument(
        "--config",
        type=Path,
        default=None,
        help="Path to published config.json (default: <repo-root>/deploy/app/config.json)",
    )
    ap.add_argument(
        "--out",
        type=Path,
        default=None,
        help="Output description.json (default: <repo-root>/deploy/app/description.json)",
    )
    ap.add_argument(
        "--overrides",
        type=Path,
        default=None,
        help="Optional JSON merged last (default: <repo-root>/deploy/description_overrides.json if present)",
    )
    ap.add_argument(
        "--image-ref",
        default=None,
        metavar="REF",
        help=(
            "Geo Process description 'name' (registry/repository, no tag). "
            "Default: env DEPLOY_IMAGE_REF (set by make publish from Makefile IMAGE_REF)."
        ),
    )
    ap.add_argument(
        "--deploy-version",
        default=None,
        metavar="VER",
        help=(
            "Geo Process description 'version' (same as Docker image tag version). "
            "Default: env DEPLOY_IMAGE_VERSION (set by make publish from Makefile IMAGE_VERSION)."
        ),
    )
    args = ap.parse_args()
    repo = args.repo_root.resolve()
    config_path = args.config or (repo / "deploy/app/config.json")
    out_path = args.out or (repo / "deploy/app/description.json")
    overrides_path = args.overrides
    if overrides_path is None:
        cand = repo / "deploy/description_overrides.json"
        overrides_path = cand if cand.is_file() else None

    image_ref = (args.image_ref or os.environ.get("DEPLOY_IMAGE_REF") or "").strip() or None
    deploy_version = (
        (args.deploy_version or os.environ.get("DEPLOY_IMAGE_VERSION") or "").strip() or None
    )

    try:
        meta = generate(
            config_path,
            out_path,
            overrides_path=overrides_path,
            image_ref=image_ref,
            deploy_version=deploy_version,
        )
    except Exception as e:
        print(f"generate_description: error: {e}", file=sys.stderr)
        return 1

    print(
        f"generate_description: tier={meta['tier']} classes={meta['class_count']} wrote {meta['out']}",
        file=sys.stderr,
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
