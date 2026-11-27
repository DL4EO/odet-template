# runs

Training output. `make train` writes `runs/<model>/<YYYYMMDD-HHMMSS>/` with `config.json`, `checkpoints/`, and TensorBoard events. `ORIENTED_DET_PROJECT_ROOT` is this product repo, so the files land here.

Everything under this folder except this README is gitignored. `make tensorboard` serves `runs/`. `make publish` and `make export-onnx` read a run from here (`EXPERIMENT=runs/<model>/<timestamp>`).
