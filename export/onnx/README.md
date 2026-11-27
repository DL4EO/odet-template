# onnx

Standard ONNX bundle for one run. `make -C export export` writes `model.onnx` here and copies the Python preprocess, NMS, and `infer_onnx.py` next to it. Those files come from the exporter; they are gitignored.

Run inference from this directory with the copied `infer_onnx.py` (needs `onnxruntime`, installed via `oriented-det[export]`). On an image larger than the export canvas, that script slices windows, maps boxes back to the source image, and merges them with rotated NMS. `make -C export zip-onnx` packs this folder into `export/onnx.zip`.
