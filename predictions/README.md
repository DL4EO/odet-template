# predictions

Validation (and optional train-split) inference, separate from the training run.

`make preds` writes `predictions/<timestamp>/predictions.json`. `make metrics` scores the newest folder, or `METRICS_PRED_DIR=` when you name one. `make eval-val` runs both.

Plots and the analysis markdown from that scoring step stay in the same timestamp folder. The folder contents are gitignored; this README is the only tracked file.
