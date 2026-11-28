#!/usr/bin/env python3
"""Stage the Hub RTMDet SS checkpoint as runs/rotated_rtmdet/pretrained/.

The staged config is the checkpoint sidecar (DOTA v1.0, 15 classes), not
configs/rotated_rtmdet/finetune.json. That recipe drops head.rtm_cls and
trains a new classifier, so it does not match these weights.
"""

from __future__ import annotations

import shutil
import sys
from pathlib import Path

SLUG = "rotated_rtmdet_dota_le90_3x"
RUN_NAME = "pretrained"
CHECKPOINT_NAME = "best_pretrained.pth"


def main() -> None:
    repo = Path(__file__).resolve().parents[1]
    try:
        from huggingface_hub import hf_hub_download
        from oriented_det.pretrained import ensure_checkpoint, load_manifest
    except ImportError as exc:
        raise SystemExit(
            "oriented-det is not installed in this Python.\n"
            "  uv venv --python 3.12 && uv pip install \"oriented-det[albumentations,export]\""
        ) from exc

    checkpoint = ensure_checkpoint(f"hf://{SLUG}")
    sidecar = checkpoint.with_suffix(".json")
    if not sidecar.is_file():
        manifest = load_manifest()
        repo_id = str(manifest.get("repo_id", "")).strip()
        revision = str(manifest.get("revision", "main")).strip() or "main"
        if not repo_id:
            raise SystemExit(f"No sidecar next to {checkpoint} and the manifest has no repo_id")
        print(f"Downloading sidecar {sidecar.name} from {repo_id} ...")
        hf_hub_download(
            repo_id=repo_id,
            filename=sidecar.name,
            revision=revision,
            local_dir=checkpoint.parent,
        )
    if not sidecar.is_file():
        raise SystemExit(f"Sidecar config not found: {sidecar}")

    experiment = repo / "runs" / "rotated_rtmdet" / RUN_NAME
    weights = experiment / "checkpoints" / CHECKPOINT_NAME
    weights.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(sidecar, experiment / "config.json")
    if not weights.is_file() or weights.stat().st_size != checkpoint.stat().st_size:
        print(f"Copying weights to {weights}")
        shutil.copy2(checkpoint, weights)
    print(experiment)


if __name__ == "__main__":
    sys.exit(main() or 0)
