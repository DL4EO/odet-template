# scripts

Scripts the packaging [`Makefile`](../Makefile) calls when it publishes a run and checks the image.

| File | What it is for |
|------|----------------|
| `publish.sh` | Copies `config.json` and `best_*.pth` from a run into `deploy/app/`, writes `description.json`, and appends a log under `deploy/logs/`. With no `EXPERIMENT`, it asks [`../../scripts/resolve_experiment.sh`](../../scripts/resolve_experiment.sh) for the latest RTMDet run |
| `generate_description.py` | Builds the Geo Process describe payload from the published config. `name` and `version` come from `IMAGE_REF` and `IMAGE_VERSION` in the deploy Makefile. Overlap comes from `production.overlap_pixels`. Optimal tile size comes from `preprocessing.target_size` |
| `test.sh` | Health check, then `POST /api/v1/process` with `TEST_IMAGE` (default `demo/dota.jpg`) |
| `test_error.sh` | Posts an empty tile to exercise the error path |
| `overlay_geojson.py` | Draws `data/result.json` onto the sample image |
| `build_m1_linux.sh` | `docker buildx` for `linux/amd64`. Optional tag argument; default `oriented-det-finetune:0.1.0` |

Author, organization, and email are merged from `deploy/description_overrides.json` when that file exists. Copy [`../description_overrides.example.json`](../description_overrides.example.json). Keys `name` and `version` in the overrides file are ignored.
