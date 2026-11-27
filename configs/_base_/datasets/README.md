# datasets

One JSON per dataset export. [`example.json`](example.json) is the starter. Edit that file for a real product. The recipe does not override these fields, so a change here is what training uses.

| Field | Starter | What it controls |
|-------|---------|------------------|
| `data_root`, `annotations_file`, `split_file` | `/path/to/tiles` and the two CSV names | Where the tiles and tables are on disk |
| `allowed_classes` | `object` | Labels the head learns |
| `map_labels` | `"raw label"` → `object` | Collapses raw CSV labels onto `allowed_classes` |
| `ignore_labels` | `_confuser` | Rows dropped before training |
| `format` | `airbus_playground` | CSV tile table. The key is the oriented-det loader name. For `dota`, `hrsid`, `fair1m`, and the other layouts the framework already knows, point `_base_` at that framework file |
| `overlap` | 256 | Overlap, in pixels, already cut into the training tiles. This is not the inference window |
| `filter_empty_gt` | `true` | Train tiles with no box after the label filters are dropped. Val is unchanged |
| `preprocessing.normalize_mean`, `normalize_std` | DOTA SS values | Per-channel normalization. These numbers are the ones the `rotated_rtmdet_dota_le90_3x` checkpoint saw. Replace them with the output of `make stats` for your tiles |

Inference sliding-window overlap is a different field, `production.overlap_pixels` in [`../../rotated_rtmdet/finetune.json`](../../rotated_rtmdet/finetune.json). The starter sets both to 256 so a 256-pixel tile export and the served windows match. Change them separately when the export overlap and the serve overlap differ.
