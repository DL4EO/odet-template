# odet-template

Template for a product on [oriented-det](https://github.com/DL4EO/oriented-det). Copy this directory to `odet-<product>` and edit the dataset path and class list. The framework stays a Python module you update on its own. This repository is licensed under the Apache License 2.0 ([LICENSE](LICENSE)), the same license as oriented-det. This repo does three things with that module:

1. **Fine-tune** — recipes in `configs/`, checkpoints in `runs/`, scores in `predictions/`.
2. **Export** — ONNX for ONNX Runtime, written under `export/onnx/`.
3. **Package** — [`deploy/`](deploy/README.md) publishes one run and builds a Docker image that serves tiles.

## Folders

| Path | What it is for |
|------|----------------|
| [`configs/`](configs/README.md) | Dataset description and the training recipe |
| [`runs/`](runs/README.md) | Checkpoints and TensorBoard logs from `make train` |
| [`predictions/`](predictions/README.md) | Validation outputs from `make preds` |
| [`export/`](export/README.md) | ONNX file for a program that already runs inference |
| [`deploy/`](deploy/README.md) | Docker image that serves tiles over HTTP |

## ONNX or Docker

Both start from the same `runs/<model>/<timestamp>/`. Pick the one the consumer runs.

| Deliverable | Build it when | What the consumer gets |
|-------------|---------------|------------------------|
| [`export/onnx/`](export/README.md) | Another program loads the network: a desktop tool, a pipeline, ONNX Runtime on a machine that does not install PyTorch. | `model.onnx` plus a Python runtime. That runtime resizes, normalizes, slices an image larger than the canvas, and runs rotated NMS. HTTP and GeoJSON stay in the caller. |
| [`deploy/`](deploy/README.md) | A service should accept a tile and return detections. | A CUDA image. `POST /api/v1/process` sends a tile and receives GeoJSON. The image applies the same `production` score floor, NMS, and sliding window. |

Use ONNX to hand the weights to existing software. Use Docker to stand up the tile API. A product can ship both from one checkpoint.

## Install

Python **3.12** (see [`.python-version`](.python-version)). Install [uv](https://docs.astral.sh/uv/) and [direnv](https://direnv.net/).

**macOS (zsh):**

```bash
brew install direnv
# in ~/.zshrc:
#   eval "$(direnv hook zsh)"
```

**Linux (bash):**

```bash
sudo apt install direnv
# in ~/.bashrc:
#   eval "$(direnv hook bash)"
```

### Module in this repo

This creates `.venv` here and installs oriented-det into it. Upgrade the module later with the same `uv pip install -e` line after you pull the framework.

```bash
cd /path/to/odet-template
uv python install 3.12
uv venv --python 3.12
source .venv/bin/activate
uv pip install "torch>=2.4.0" "torchvision>=0.19.0" \
  --index-url https://download.pytorch.org/whl/cu128
uv pip install -e "/path/to/oriented-det[albumentations,export]"
direnv allow
```

Use the CPU wheel index when this machine has no CUDA. `[albumentations,export]` matches the starter recipe (albumentations on) and `make export-onnx`.

An editable install keeps Hub weights in that checkout’s `pretrained/` directory (`hf://rotated_rtmdet_dota_le90_3x` downloads there on first train). A non-editable wheel stores them in `pretrained/` next to the installed package. Either way, `ORIENTED_DET_PRETRAINED_DIR` moves the cache.

The Docker build does not install from the venv. It copies the framework source from `ORIENTED_DET_ROOT` (default `../oriented-det`). Keep that checkout on disk even when `.venv` lives in this repo.

### Checkout venv

If oriented-det already has `.venv` with an editable install, leave it there. [`.envrc`](.envrc) uses `../oriented-det/.venv` when this repo has no `.venv` of its own. Point elsewhere with `export ORIENTED_DET_ROOT=/path/to/oriented-det` before `cd` here.

`direnv allow` once per clone. After that, `cd` into the repo loads the venv and sets `ORIENTED_DET_PROJECT_ROOT` to this directory, so `runs/` and `predictions/` are written here.

```bash
make check-install
```

## Train

Set `dataset.data_root` and the class list in [`configs/_base_/datasets/example.json`](configs/_base_/datasets/example.json). The default recipe is RTMDet-S single-scale: [`configs/rotated_rtmdet/finetune.json`](configs/rotated_rtmdet/finetune.json) (`hf://rotated_rtmdet_dota_le90_3x`).

```bash
make help
make wizard
make train
make eval-val
make publish
make export-onnx EXPERIMENT=runs/rotated_rtmdet/<timestamp>
```

`make publish` fills `deploy/app/` from the newest run. `make -C deploy build` then generates the image from `ORIENTED_DET_ROOT` and that published tree. Copy a tile to `deploy/data/tile.jpg` (or pass `TEST_IMAGE=`) before `make -C deploy test`.
