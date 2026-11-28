# odet-template

Template for a product on [oriented-det](https://github.com/DL4EO/oriented-det). Copy this directory to `odet-<product>` and edit the dataset path and class list. Install the framework as a package and upgrade that package on its own. An editable checkout is only for work on oriented-det itself. This repository is licensed under the Apache License 2.0 ([LICENSE](LICENSE)), the same license as oriented-det. This repo does three things with that module:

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
| [`demo/`](demo/README.md) | One DOTA tile used to try export and deploy before a fine-tune |
| [`scripts/`](scripts/README.md) | Chooses the default RTMDet run, and stages the Hub checkpoint |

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

### Package in this repo

This is the usual setup. It creates `.venv` here and installs oriented-det into it as a package. Upgrade later with the same `uv pip install` line.

```bash
cd /path/to/odet-template
uv python install 3.12
uv venv --python 3.12
source .venv/bin/activate
uv pip install "torch>=2.4.0" "torchvision>=0.19.0" \
  --index-url https://download.pytorch.org/whl/cu128
uv pip install "oriented-det[albumentations,export]"
direnv allow
```

Use the CPU wheel index when this machine has no CUDA. `[albumentations,export]` matches the starter recipe (albumentations on) and `make export-onnx`.

To install a checkout as a package, without following later edits in that tree, drop the index and point at the directory:

```bash
uv pip install "/path/to/oriented-det[albumentations,export]"
```

A package install stores Hub weights in `pretrained/` next to the installed package. `hf://rotated_rtmdet_dota_le90_3x` downloads there on first train. `ORIENTED_DET_PRETRAINED_DIR` moves that cache.

The Docker build does not use this venv. It runs `pip install --upgrade oriented-det` inside the image, so a rebuild picks up the current package. A checkout is not required to build the image.

### Editable checkout

Use this when you are changing oriented-det and want this product to see those edits immediately:

```bash
uv pip install -e "/path/to/oriented-det[albumentations,export]"
```

Hub weights then land in that checkout’s `pretrained/` directory.

If that checkout already has its own `.venv`, you can skip the venv in this repo. [`.envrc`](.envrc) uses `../oriented-det/.venv` when `.venv` is absent here. Point elsewhere with `export ORIENTED_DET_ROOT=/path/to/oriented-det` before `cd` here.

`direnv allow` once per clone, for either install. After that, `cd` into the repo loads the venv and sets `ORIENTED_DET_PROJECT_ROOT` to this directory, so `runs/` and `predictions/` are written here.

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
make export-onnx
```

`make publish` and `make export-onnx` use the latest `runs/rotated_rtmdet/<timestamp>` when `runs/` and `configs/` contain no other model. Once another model is added, set `EXPERIMENT=runs/<model>/<timestamp>`.

To try the detector before any fine-tune, publish or export the Hub RTMDet SS checkpoint (`hf://rotated_rtmdet_dota_le90_3x`, the 15 DOTA classes). That path uses the checkpoint sidecar, not `finetune.json`, because the fine-tune recipe replaces the classifier.

```bash
make publish-pretrained
make export-pretrained
make infer-dota
```

`make -C deploy build` then generates the image, installing the oriented-det package from the index and copying that published tree. `make -C deploy test` posts [`demo/dota.jpg`](demo/dota.jpg). Pass `TEST_IMAGE=` to post a different tile.
