# configs

Training recipes for this product. The default, and the only recipe in this tree, is RTMDet-S single-scale: [`rotated_rtmdet/finetune.json`](rotated_rtmdet/finetune.json).

A second model is a new folder and a new JSON, for example `configs/rotated_fcos/finetune.json`. The exporter already maps a run folder name (`rotated_rtmdet`, `rotated_faster_rcnn`, `rotated_fcos`, `oriented_rcnn`) to an ONNX mode. Adding the folder is what adds the recipe.

A recipe lists `_base_` files. A path that exists next to the recipe is read from this repo. A path with the `@odet:` prefix, and any relative path that is not in this repo, is read from the oriented-det install (`configs/` in an editable checkout, or the vendored `oriented_det/configs` in a wheel). Override that tree with `ORIENTED_DET_CONFIG_ROOT`.

| Path | What it is for |
|------|----------------|
| [`_base_/datasets/`](_base_/datasets/README.md) | Tiles, annotations, class list, split, and the normalization this product trains with |
| [`rotated_rtmdet/finetune.json`](rotated_rtmdet/finetune.json) | Default: RTMDet-S SS, DOTA init, classifier retrained, 36 epochs |

```bash
make train
make train CONFIG=configs/rotated_rtmdet/finetune.json
```
