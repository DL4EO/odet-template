# data

Files the deploy smoke test reads and writes.

| File | What it is for |
|------|----------------|
| `tile.jpg` | Sample image for `make test`. Not in the template. Gitignored once you add it. Copy a tile here, or pass `TEST_IMAGE=/path/to/tile.tif` |
| `result.json` | GeoJSON from `POST /api/v1/process`. Gitignored |
| `result_overlay.png` | The same detections drawn on the tile. Gitignored |
| `arial.ttf` | Optional font for overlay labels. When it is absent, overlay uses Pillow’s default font |

Put the sample tile in this folder before `make test`. The API container does not mount this directory; the test client on the host reads it.
