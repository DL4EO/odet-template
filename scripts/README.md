# scripts

Shared helpers for this product repo.

| File | What it is for |
|------|----------------|
| [`resolve_experiment.sh`](resolve_experiment.sh) | Chooses the run for `make publish` and `make export-onnx` when `EXPERIMENT` is unset. Prints the latest `runs/rotated_rtmdet/<timestamp>` that has `checkpoints/best_*.pth`, and only when `runs/` and `configs/` contain no other model. Otherwise it exits and asks for `EXPERIMENT=` |
| [`stage_pretrained.py`](stage_pretrained.py) | Downloads `hf://rotated_rtmdet_dota_le90_3x` and its DOTA sidecar into `runs/rotated_rtmdet/pretrained/`. `make publish-pretrained` and `make export-pretrained` call it |
