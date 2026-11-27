# app

Process that the packaging image runs. `app.py` is the entrypoint. `inference.py` loads the published checkpoint through the oriented-det module (`tools.inference.run_inference_auto`). `v1.py` and `tile_geo_process_api.yaml` are the HTTP API. `predict.py` is the single-tile helper.

`config.json` and `description.json` are written by `make publish` and gitignored. Weights go in [`weights/`](weights/README.md).

Inference follows the `production` block of the published `config.json`. For the default RTMDet recipe those fields are:

| Field | Role |
|-------|------|
| `score_threshold`, `per_class_score_threshold` | Score floors after decode |
| `final_nms_iou_threshold` | Rotated NMS after decode |
| `overlap_pixels` | Sliding-window step on a large image. Separate from `dataset.overlap`, which describes how the training tiles were cut. `null` uses 200 px |
| `ignore_margin_pixels` | Drops boxes whose centroid sits in the outer margin (`null` uses `dataset.overlap / 2`; `0` keeps edge boxes) |
| `max_detections_per_image` | Cap after NMS |
| `stick_to_model_canvas` | Keep `preprocessing.target_size` |
| `use_first_image_canvas` | Grow the square canvas from the first image when stick is false |

A two-stage recipe can also publish RPN fields (`rpn_pre_nms_top_n`, `rpn_post_nms_top_n`, `inference_pre_nms_score_threshold`). RTMDet does not read them.

The container listens on port 8080. `GET /api/v1/health` and `GET /api/v1/describe` are the probes; `POST /api/v1/process` returns a GeoJSON `FeatureCollection` of rotated boxes.
