# rotated_rtmdet

Default fine-tune: RTMDet-S single-scale (SS). [`finetune.json`](finetune.json) is what `make train` runs when `CONFIG` is unset.

It inherits the DOTA SS schedule from the oriented-det module (`dota_le90_3x_s.json`: CSPNeXt-S, 36 epochs, AdamW, EMA, mosaic off, random rotate) and the dataset in [`../_base_/datasets/example.json`](../_base_/datasets/example.json). Class list, tile overlap, empty-tile filtering, and normalization are set in that dataset file. The init checkpoint is `hf://rotated_rtmdet_dota_le90_3x` (official Task 1 77.60%). `head.rtm_cls` is left out of the load so the classifier is trained for this product’s classes.

The same Hub checkpoint can be exported and deployed without a fine-tune, with its original 15 DOTA classes. From the product root: `make publish-pretrained` and `make export-pretrained`. Those targets stage the sidecar config under `runs/rotated_rtmdet/pretrained/`. They do not load this recipe.

`production` in this file is what publish and the ONNX sidecar use at inference. `score_threshold` starts at **0.45**, the SS deploy floor. `overlap_pixels` is the sliding window on a large image, not the overlap baked into the training tiles (`dataset.overlap` in the dataset file). Change the score after you score `predictions/`.

```bash
make train
make train CONFIG=configs/rotated_rtmdet/finetune.json
```
