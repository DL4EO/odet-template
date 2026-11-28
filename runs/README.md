# runs

Training output. `make train` writes `runs/<model>/<YYYYMMDD-HHMMSS>/` with `config.json`, `checkpoints/`, and TensorBoard events. `ORIENTED_DET_PROJECT_ROOT` is this product repo, so the files land here.

Everything under this folder except this README is gitignored. `make tensorboard` serves `runs/`. `make publish` and `make export-onnx` read a run from here. When this folder and `configs/` contain only RTMDet, they use the latest `runs/rotated_rtmdet/<timestamp>`. Otherwise set `EXPERIMENT=runs/<model>/<timestamp>`. `make publish-pretrained` and `make export-pretrained` write `runs/rotated_rtmdet/pretrained/` from the Hub checkpoint and use that directory instead of a fine-tune.
