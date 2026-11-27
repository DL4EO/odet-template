# deploy

Packaging tool for this product. It takes one fine-tuned run and produces a Docker image. The image accepts a tile over HTTP and returns GeoJSON, and it applies the published `production` score floor, NMS, and sliding window. Use [`export/`](../export/README.md) when another program should load `model.onnx`: that bundle slices and runs NMS in Python, and the caller keeps HTTP and GeoJSON. The detector inside this image is the oriented-det package, installed with `pip install --upgrade` at build time.

| Path | What it is for |
|------|----------------|
| [`app/`](app/README.md) | Process baked into the image, plus the config and weights `make publish` copies in |
| [`scripts/`](scripts/README.md) | Publish, describe-payload, and smoke tests |
| [`data/`](data/README.md) | Sample tile and the JSON / overlay written by `make test` |
| [`logs/`](logs/README.md) | One log per `make publish` |
| [`Dockerfile`](Dockerfile) | Image recipe. Installs the oriented-det package from the index |
| [`Makefile`](Makefile) | `REGISTRY`, `IMAGE_REPOSITORY`, `IMAGE_VERSION`, and the targets below |
| [`requirements-deploy.txt`](requirements-deploy.txt) | Sanic and the libraries the image adds on top of PyTorch |
| [`description_overrides.example.json`](description_overrides.example.json) | Author, organization, email. Copy to `description_overrides.json` (gitignored) |

`IMAGE_REPOSITORY` defaults to `oriented-det-finetune` and `REGISTRY` is empty, so the local tag is `oriented-det-finetune:0.1.0`. Set both when you push a real product image.

## 1. Publish a run into the image context

From `deploy/` (or `make publish` at the repo root). With no arguments, the newest `runs/<model>/<timestamp>/` that has `checkpoints/best_*.pth` is copied.

```bash
make publish
make publish EXPERIMENT=runs/rotated_rtmdet/<timestamp> CHECKPOINT=best_mAP_0.50.pth
```

That writes `app/config.json`, `app/weights/model.pth`, and `app/description.json`. The image serves the published `production` block (score floor, NMS, sliding window). `description.json` takes `requirements.overlap_size` from `production.overlap_pixels` and `requirements.tile_size.optimal` from `preprocessing.target_size`. Ground resolution stays on each request. It is not a field of the recipe. Edit the recipe, then publish again.

## 2. Build the image

The Dockerfile installs PyTorch, then `pip install --upgrade oriented-det`, then copies the published `deploy/app/` tree. A rebuild upgrades the framework package. No checkout is mounted into the build.

```bash
cd deploy
make build
make build-linux    # linux/amd64 from Apple Silicon
make push           # after docker login, when REGISTRY is set
```

## 3. Run and check

```bash
make serve          # GPU, host 8888 → container 8080
make serve-cpu
# Put a tile at data/tile.jpg first, or pass TEST_IMAGE=/path/to/tile.tif.
make test           # health, POST that tile, write data/result_overlay.png
```

The container listens on port 8080. `GET /api/v1/health` and `GET /api/v1/describe` are the probes. `POST /api/v1/process` takes a tile and returns a GeoJSON `FeatureCollection`.

To run the same process on the host, with the venv from the repo [README](../README.md) and a published config plus weights:

```bash
uv pip install -r deploy/requirements-deploy.txt
cd deploy/app && python app.py
```
