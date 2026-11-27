# weights

Checkpoint the packaging step bakes into the image. `make publish` writes `model.pth` from `runs/<model>/<timestamp>/checkpoints/`. The directory is gitignored except this README. Publish again to replace the file before `make build`.
