# data

Files the deploy smoke test reads and writes.

| File | What it is for |
|------|----------------|
| `tile.jpg` | Optional replacement for the demo tile. Gitignored. `make test` uses [`../../demo/dota.jpg`](../../demo/dota.jpg) unless `TEST_IMAGE=` is set |
| `result.json` | GeoJSON from `POST /api/v1/process`. Gitignored |
| `result_overlay.png` | The same detections drawn on the tile. Gitignored |
| `arial.ttf` | Optional font for overlay labels. When it is absent, overlay uses Pillow’s default font |

The default request image is [`../../demo/dota.jpg`](../../demo/README.md). The API container does not mount that file; the test client on the host reads it.
