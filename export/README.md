# export

ONNX build of a trained run, for a program that loads the network itself. The graph is the backbone, the head, and the box decode. The Python files copied beside it resize, normalize, slice an image larger than the canvas, and run rotated NMS. HTTP and GeoJSON stay in the caller. The Docker image in [`deploy/`](../deploy/README.md) is the other delivery: a service that does that I/O for you, with PyTorch inside the container. The graph is produced by the oriented-det module (`python -m export onnx`).

| Path | What it is for |
|------|----------------|
| [`onnx/`](onnx/README.md) | Pre-NMS ONNX plus the Python runtime the exporter copies beside it. For ONNX Runtime. |

```bash
make -C export export
make -C export zip-onnx
make export-pretrained
make infer-dota
```

`make export-onnx` from the repo root is the same as `make -C export export`. With no `EXPERIMENT`, both use the latest `runs/rotated_rtmdet/<timestamp>` when `runs/` and `configs/` contain no other model. Pass `EXPERIMENT=runs/<model>/<timestamp>` once another model is present. `make export-pretrained` exports the Hub RTMDet SS checkpoint instead, using its DOTA sidecar. `make infer-dota` runs that ONNX file on [`../demo/dota.jpg`](../demo/dota.jpg) and writes `demo/out/`. The exporter selects the ONNX mode from the run folder: `rotated_rtmdet` → `rotated_rtmdet_pre_nms`, `rotated_faster_rcnn` → `faster_rcnn_pre_nms`, `rotated_fcos` → `rotated_fcos_pre_nms`, `oriented_rcnn` → `oriented_rcnn_pre_nms`.

Generated `model.onnx`, sidecars, and `export/onnx.zip` are gitignored. The README in `onnx/` stays tracked.

## TODO

There are many formats available (TensorRT, OpenVINO, CoreML, LiteRT, RKNN, Hailo, and more). This product only adds a format when a consumer cannot load the ONNX file. Rotated NMS stays in the Python sidecar, so a new engine still needs that postprocess unless a later task folds NMS into the graph.

| | Format | When to add it |
|---|--------|----------------|
| done | ONNX (`export/onnx/`) | A program loads the network with ONNX Runtime. |
| next | TensorRT (`.engine`), built on the target GPU from that ONNX, FP16 first | The tile service must run faster than the PyTorch image on NVIDIA. |
| next | ONNX FP16, then INT8 with a calibration set of tiles | The same ONNX consumer wants a smaller or faster file. |
| later | OpenVINO | The host is an Intel CPU server and ONNX Runtime is too slow. |
| if asked | CoreML | A Mac or iOS app loads the model. |
| out of scope | TorchScript, TensorFlow, LiteRT, Edge TPU, NCNN, MNN, Paddle, RKNN, Hailo, Ascend, QNN, Axelera, and the other chip compilers | A named device asks for that file. The Docker image remains the way to serve tiles. |
